import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/habit_model.dart';
import '../repositories/habit_repository.dart';
import '../repositories/sync_repository.dart';
import '../services/app_logger.dart';
import '../services/notification_service.dart';
import 'habit_notifier.dart';
import 'sync_notifier.dart';
import 'today_notifier.dart';

/// Status sinkronisasi otomatis ke Supabase.
enum AutoSyncStatus {
  /// Belum login (atau Supabase tidak tersedia): tidak ada sinkronisasi.
  notLoggedIn,

  /// Dimatikan oleh pengguna lewat sakelar di layar Cloud Sync.
  off,

  /// Ada perubahan lokal yang menunggu dikirim (jeda / offline).
  pending,

  /// Sedang mengirim / mengambil data.
  syncing,

  /// Data HP dan cloud sama.
  synced,

  /// Percobaan terakhir gagal (mis. tidak ada internet); akan dicoba lagi.
  error,

  /// HP dan cloud punya data berbeda dan tidak bisa dipastikan mana yang
  /// terbaru (HP ini belum pernah sinkron, atau keduanya berubah sejak sinkron
  /// terakhir): pengguna harus memilih Backup (data HP) atau Restore (cloud).
  conflict,
}

@immutable
class AutoSyncState {
  const AutoSyncState({
    this.status = AutoSyncStatus.notLoggedIn,
    this.enabled = true,
    this.lastSyncedAt,
  });

  final AutoSyncStatus status;
  final bool enabled;
  final DateTime? lastSyncedAt;

  AutoSyncState copyWith({
    AutoSyncStatus? status,
    bool? enabled,
    DateTime? lastSyncedAt,
  }) =>
      AutoSyncState(
        status: status ?? this.status,
        enabled: enabled ?? this.enabled,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      );
}

/// Jeda sebelum perubahan dikirim (beberapa ketukan beruntun = 1 upload).
/// Bisa diganti di tes.
final autoSyncDebounceProvider =
    Provider<Duration>((ref) => const Duration(seconds: 5));

/// Jeda percobaan ulang setelah gagal (mis. offline).
final autoSyncRetryProvider =
    Provider<Duration>((ref) => const Duration(minutes: 1));

/// Membatalkan semua pengingat di HP (dipakai saat data lokal berganti
/// akun). Bisa diganti di tes.
final autoSyncCancelRemindersProvider = Provider<Future<void> Function()>(
    (ref) => NotificationService().cancelAllReminders);

/// Langkah yang diambil satu putaran sinkron (lihat [AutoSyncNotifier._decide]).
enum _SyncStep { none, upload, download, ask }

/// Sinkronisasi otomatis "snapshot" ke Supabase (tabel `user_data`):
/// - setiap putaran membaca cloud dulu, lalu membandingkannya dengan data HP
///   dan dengan isi sinkron terakhir ([AutoSyncNotifier.baseKey]);
/// - hanya HP yang berubah -> backup (beberapa detik setelah perubahan);
/// - hanya cloud yang berubah (mis. dari HP lain) -> restore;
/// - HP belum pernah sinkron dan datanya kosong -> restore;
/// - keduanya berubah, atau HP berisi data tetapi belum pernah sinkron ->
///   berhenti dan meminta pilihan pengguna, tidak ada yang ditimpa diam-diam;
/// - gagal/offline -> tetap "menunggu", dicoba lagi otomatis dan saat
///   aplikasi dibuka kembali.
///
/// autoDispose: hidup selama `MainScreen` (setelah login) memakainya, dan
/// dibangun ulang (cek awal lagi) setelah logout -> login.
final autoSyncProvider =
    NotifierProvider.autoDispose<AutoSyncNotifier, AutoSyncState>(
        AutoSyncNotifier.new);

class AutoSyncNotifier extends Notifier<AutoSyncState> {
  static final _log = AppLogger.get('autosync');

  static const String enabledKey = 'rutinku_auto_sync_enabled';
  static const String lastSyncKey = 'rutinku_last_sync_at';
  static const String pendingKey = 'rutinku_sync_pending';

  /// Isi daftar rutinitas pada sinkron terakhir. Pembanding untuk tahu sisi
  /// mana yang berubah sejak itu: HP ini, cloud (dari HP lain), atau keduanya.
  static const String baseKey = 'rutinku_sync_base';

  /// Isi yang sedang dikirim. Jika balasan server hilang di jalan, cloud
  /// sudah berisi data ini walaupun [baseKey] belum diperbarui; tanpa catatan
  /// ini kiriman HP sendiri disangka perubahan dari HP lain.
  static const String uploadingKey = 'rutinku_sync_uploading';

  /// ID akun pemilik data rutinitas lokal. Data lokal (SharedPreferences)
  /// dipakai bersama semua akun di HP yang sama, jadi harus ditandai agar
  /// rutinitas akun A tidak muncul (dan ter-backup) di akun B.
  static const String ownerKey = 'rutinku_data_owner';

  /// Kunci yang disimpan per akun saat berganti akun.
  static const List<String> perAccountKeys = [
    HabitRepository.storageKey,
    lastSyncKey,
    pendingKey,
    baseKey,
    uploadingKey,
  ];

  /// Kunci simpanan data lokal milik akun [userId] yang sedang tidak login.
  static String stashKey(String key, String userId) => '${key}__$userId';

  late SyncRepository _repo;
  late Clock _clock;
  late Duration _debounce;
  late Duration _retryDelay;

  Timer? _debounceTimer;
  Timer? _retryTimer;
  String? _lastSeenJson;

  /// Salinan [baseKey] di memori, sudah dirapikan lewat [_normalize].
  /// `null` = belum diketahui (belum pernah sinkron, atau versi lama aplikasi).
  String? _baseJson;
  bool _disposed = false;

  /// Putaran sinkron berjalan bergantian, supaya dua putaran tidak
  /// memutuskan dari data yang sama.
  Future<void> _queue = Future<void>.value();
  int _running = 0;

  /// True selama cek awal: perubahan daftar rutinitas yang dipicu oleh
  /// pergantian akun / restore otomatis tidak boleh memicu upload.
  bool _initializing = false;

  @override
  AutoSyncState build() {
    _repo = ref.watch(syncRepositoryProvider);
    _clock = ref.watch(clockProvider);
    _debounce = ref.watch(autoSyncDebounceProvider);
    _retryDelay = ref.watch(autoSyncRetryProvider);
    _disposed = false;

    final observer = _ResumeObserver(_onResume);
    WidgetsBinding.instance.addObserver(observer);
    ref.onDispose(() {
      _disposed = true;
      _debounceTimer?.cancel();
      _retryTimer?.cancel();
      WidgetsBinding.instance.removeObserver(observer);
    });

    // Setiap perubahan daftar rutinitas (tambah/edit/centang/hapus/restore).
    ref.listen<AsyncValue<List<HabitModel>>>(habitNotifierProvider,
        (_, next) {
      final habits = next.value;
      if (habits == null || next.isLoading) return;
      final json = jsonEncode(habits.map((h) => h.toMap()).toList());
      final first = _lastSeenJson == null;
      if (json == _lastSeenJson) return;
      _lastSeenJson = json;
      // Sama dengan isi sinkron terakhir = hasil restore, bukan perubahan
      // pengguna yang perlu dikirim.
      if (!first && json != _baseJson) _onLocalChange();
    }, fireImmediately: true);

    Future.microtask(_start);
    return const AutoSyncState();
  }

  // ---------------------------------------------------------------------------
  // API untuk UI
  // ---------------------------------------------------------------------------

  /// Sakelar "Sinkron otomatis" di layar Cloud Sync.
  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, enabled);
    _log.info('Sinkron otomatis ${enabled ? 'dinyalakan' : 'dimatikan'}');
    if (!enabled) {
      _debounceTimer?.cancel();
      _retryTimer?.cancel();
      _update((s) => s.copyWith(status: AutoSyncStatus.off, enabled: false));
      return;
    }
    _update((s) => s.copyWith(enabled: true));
    await _start();
  }

  /// Tombol "Sinkronkan sekarang".
  Future<void> syncNow() async {
    if (!state.enabled || state.status == AutoSyncStatus.conflict) return;
    if (!_loggedIn()) return;
    await _sync();
  }

  /// Dipanggil setelah Backup/Restore manual berhasil: data HP & cloud kini
  /// sama, konflik (jika ada) selesai. Perubahan yang dibuat selama prosesnya
  /// berjalan dikirim menyusul.
  Future<void> recordManualSync() async {
    // Hanya memperbarui status; tidak boleh menggagalkan backup/restore
    // manual yang sudah berhasil.
    try {
      final prefs = await SharedPreferences.getInstance();
      final localJson = _localJson(prefs);
      await _markSynced(prefs, _repo.lastSyncedJson ?? localJson);
      if (await _hasUnsentChange()) _onLocalChange();
    } catch (e, s) {
      _log.warning('Gagal mencatat sinkron manual', e, s);
    }
  }

  /// Dipanggil sebelum logout: kirim perubahan yang tertunda (jika bisa),
  /// lalu pindahkan data lokal ke simpanan milik akun ini dan kosongkan
  /// layar, agar akun berikutnya tidak melihat rutinitas akun ini. Data
  /// tidak dihapus: akan dikembalikan saat akun yang sama login lagi.
  Future<void> prepareLogout() async {
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getBool(pendingKey) ?? false;
      if (_loggedIn() &&
          state.enabled &&
          state.status != AutoSyncStatus.conflict &&
          (pending ||
              state.status == AutoSyncStatus.pending ||
              state.status == AutoSyncStatus.error)) {
        await _sync(scheduleRetry: false);
      }
      final owner = prefs.getString(ownerKey) ?? _userId();
      if (owner != null) await _stash(prefs, owner);
      await prefs.remove(ownerKey);
      _debounceTimer?.cancel();
      _retryTimer?.cancel();
      await _cancelReminders();
      _baseJson = null;
      _update((s) => const AutoSyncState(status: AutoSyncStatus.notLoggedIn));
      ref.invalidate(habitNotifierProvider);
      _log.info('Data lokal disimpan untuk akun sebelumnya (logout)');
    } catch (e, s) {
      _log.warning('Gagal menyiapkan logout', e, s);
    }
  }

  // ---------------------------------------------------------------------------
  // Alur internal
  // ---------------------------------------------------------------------------

  Future<void> _start() async {
    try {
      await _startUnsafe();
    } catch (e, st) {
      // Mis. penyimpanan lokal tidak tersedia: jangan sampai crash.
      _log.warning('Sinkron otomatis tidak dapat dimulai', e, st);
      _update((s) => s.copyWith(status: AutoSyncStatus.notLoggedIn));
    }
  }

  Future<void> _startUnsafe() async {
    if (_disposed) return;
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    final enabled = prefs.getBool(enabledKey) ?? true;
    _update((s) => s.copyWith(enabled: enabled));

    if (!_loggedIn()) {
      _update((s) => s.copyWith(status: AutoSyncStatus.notLoggedIn));
      return;
    }

    _initializing = true;
    try {
      // Pastikan data lokal milik akun yang login (berlaku juga saat
      // sinkron otomatis dimatikan).
      await _ensureOwner(prefs);
      if (_disposed) return;
      final base = prefs.getString(baseKey);
      _baseJson = base == null ? null : _normalize(base);
      final last = DateTime.tryParse(prefs.getString(lastSyncKey) ?? '');
      _update((s) => s.copyWith(lastSyncedAt: last));
      if (!enabled) {
        _update((s) => s.copyWith(status: AutoSyncStatus.off));
        return;
      }
      await _sync();
    } finally {
      _initializing = false;
    }
    // Perubahan pengguna selama cek awal tetap dikirim.
    if (state.status == AutoSyncStatus.synced && await _hasUnsentChange()) {
      _onLocalChange();
    }
  }

  /// Menukar data lokal bila milik akun lain: data akun lama disimpan
  /// (tidak dihapus), data akun ini dikembalikan dari simpanan bila ada.
  /// Data tanpa pemilik (versi lama aplikasi) dianggap milik akun ini.
  Future<void> _ensureOwner(SharedPreferences prefs) async {
    final uid = _userId();
    if (uid == null) return;
    final owner = prefs.getString(ownerKey);
    if (owner == uid) return;

    var changed = false;
    if (owner != null) {
      await _stash(prefs, owner);
      changed = true;
      _log.info('Data lokal milik akun lain disimpan, berganti akun');
    }
    final restored = await _unstash(prefs, uid);
    changed = changed || restored;
    await prefs.setString(ownerKey, uid);

    if (changed) {
      // Alarm akun lama dibatalkan, alarm akun ini dijadwalkan lagi.
      await _resyncReminders();
      ref.invalidate(habitNotifierProvider);
    }
  }

  /// Memindahkan data lokal saat ini ke simpanan milik [userId].
  Future<void> _stash(SharedPreferences prefs, String userId) async {
    for (final key in perAccountKeys) {
      final value = prefs.get(key);
      final target = stashKey(key, userId);
      if (value is String) {
        await prefs.setString(target, value);
      } else if (value is bool) {
        await prefs.setBool(target, value);
      } else {
        await prefs.remove(target);
      }
      await prefs.remove(key);
    }
  }

  /// Mengembalikan simpanan milik [userId]; false bila tidak ada.
  Future<bool> _unstash(SharedPreferences prefs, String userId) async {
    final hasStash = perAccountKeys
        .any((key) => prefs.containsKey(stashKey(key, userId)));
    if (!hasStash) return false;
    for (final key in perAccountKeys) {
      final source = stashKey(key, userId);
      final value = prefs.get(source);
      if (value is String) {
        await prefs.setString(key, value);
      } else if (value is bool) {
        await prefs.setBool(key, value);
      } else {
        await prefs.remove(key);
      }
      await prefs.remove(source);
    }
    _log.info('Data lokal akun ini dikembalikan dari simpanan');
    return true;
  }

  Future<void> _resyncReminders() async {
    try {
      await ref.read(reminderResyncProvider)();
    } catch (e, s) {
      _log.warning('Gagal menyusun ulang pengingat', e, s);
    }
  }

  Future<void> _cancelReminders() async {
    try {
      await ref.read(autoSyncCancelRemindersProvider)();
    } catch (e, s) {
      _log.warning('Gagal membatalkan pengingat', e, s);
    }
  }

  /// Satu putaran sinkron: baca cloud, bandingkan, lalu kirim, ambil, atau
  /// tanyakan. Tidak pernah melempar error.
  ///
  /// [quiet]: hanya mengecek perubahan dari HP lain saat aplikasi dibuka
  /// lagi; jika gagal (offline) status "tersinkron" tidak berubah.
  Future<void> _sync({bool scheduleRetry = true, bool quiet = false}) {
    if (!quiet) {
      _debounceTimer?.cancel();
      _retryTimer?.cancel();
    }
    _running++;
    final result = _queue.then((_) async {
      try {
        await _syncOnce(quiet: quiet);
      } catch (e, s) {
        _log.warning('Sinkron otomatis gagal', e, s);
        if (!quiet || await _hasUnsentChange()) {
          _failed(scheduleRetry: scheduleRetry);
        }
      } finally {
        _running--;
      }
    });
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<bool> _hasUnsentChange() async {
    final prefs = await SharedPreferences.getInstance();
    return _normalize(_localJson(prefs)) != _baseJson;
  }

  Future<void> _syncOnce({required bool quiet}) async {
    if (_disposed) return;
    if (!_loggedIn()) {
      _update((s) => s.copyWith(status: AutoSyncStatus.notLoggedIn));
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    final owner = prefs.getString(ownerKey);
    if (!quiet) _update((s) => s.copyWith(status: AutoSyncStatus.syncing));

    final cloud = await _repo.fetchHabitsFromCloud();
    // Akun bisa logout selama menunggu jaringan: datanya sudah dipindahkan,
    // jadi hasil ini tidak boleh ditulis ke penyimpanan akun berikutnya.
    if (_disposed || prefs.getString(ownerKey) != owner) return;

    // Dibaca SESUDAH cloud, agar ketukan selama menunggu ikut dihitung.
    final stored = prefs.getString(HabitRepository.storageKey);
    final local = _decode(stored ?? '[]');
    switch (_decide(prefs, local: local, cloud: cloud)) {
      case _SyncStep.none:
        await _markSynced(prefs, _encode(cloud));
      case _SyncStep.upload:
        await _upload(prefs, _encode(local!), owner);
      case _SyncStep.download:
        final replaced = await ref
            .read(habitRepositoryProvider)
            .replaceAll(cloud, expectedJson: stored);
        // Data HP baru saja berubah: putuskan ulang dari data terbaru.
        if (!replaced) return _syncOnce(quiet: quiet);
        _log.info('Restore otomatis: ${cloud.length} rutinitas dari cloud');
        await _markSynced(prefs, _encode(cloud));
        await _resyncReminders();
        if (!_disposed) ref.invalidate(habitNotifierProvider);
      case _SyncStep.ask:
        _log.warning('Data HP & cloud berbeda, menunggu pilihan pengguna');
        _update((s) => s.copyWith(status: AutoSyncStatus.conflict));
    }
  }

  /// Menentukan sisi mana yang terbaru. [local] `null` = JSON di HP rusak,
  /// yang tidak boleh pernah terkirim ke cloud.
  _SyncStep _decide(
    SharedPreferences prefs, {
    required List<HabitModel>? local,
    required List<HabitModel> cloud,
  }) {
    // Cloud kosong tidak pernah mengosongkan HP: bisa jadi baris datanya
    // belum ada, bukan sengaja dihapus.
    if (cloud.isEmpty) {
      return local == null || local.isEmpty ? _SyncStep.none : _SyncStep.upload;
    }
    if (local == null) return _SyncStep.download;

    final localJson = _encode(local);
    final cloudJson = _encode(cloud);
    if (localJson == cloudJson) return _SyncStep.none;

    if (!prefs.containsKey(lastSyncKey)) {
      return local.isEmpty ? _SyncStep.download : _SyncStep.ask;
    }
    final base = _baseJson;
    if (base == null) {
      // Terakhir sinkron dengan versi lama aplikasi: yang diketahui hanya
      // ada tidaknya perubahan HP yang belum terkirim.
      return prefs.getBool(pendingKey) ?? false
          ? _SyncStep.upload
          : _SyncStep.ask;
    }
    final sent = prefs.getString(uploadingKey);
    final cloudIsOurs =
        cloudJson == base || (sent != null && cloudJson == _normalize(sent));
    if (cloudIsOurs) return _SyncStep.upload;
    return localJson == base ? _SyncStep.download : _SyncStep.ask;
  }

  Future<void> _upload(
    SharedPreferences prefs,
    String localJson,
    String? owner,
  ) async {
    await prefs.setBool(pendingKey, true);
    await prefs.setString(uploadingKey, localJson);
    if (_disposed || prefs.getString(ownerKey) != owner) return;
    await _repo.backupHabitsToCloud();
    if (_disposed || prefs.getString(ownerKey) != owner) return;
    _log.info('Backup otomatis berhasil');
    await _markSynced(prefs, _repo.lastSyncedJson ?? localJson);
    // Perubahan yang dibuat selama pengiriman dikirim menyusul.
    if (await _hasUnsentChange()) _onLocalChange();
  }

  void _onLocalChange() {
    if (_initializing) return;
    if (!state.enabled ||
        state.status == AutoSyncStatus.conflict ||
        state.status == AutoSyncStatus.notLoggedIn ||
        state.status == AutoSyncStatus.off) {
      return;
    }
    if (!_loggedIn()) return;
    _update((s) => s.copyWith(status: AutoSyncStatus.pending));
    SharedPreferences.getInstance()
        .then((p) => p.setBool(pendingKey, true))
        .catchError((Object _) => false);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounce, _sync);
  }

  void _onResume() {
    if (_disposed || !state.enabled || _running > 0) return;
    switch (state.status) {
      case AutoSyncStatus.pending || AutoSyncStatus.error:
        _sync();
      case AutoSyncStatus.synced:
        // HP lain mungkin sudah mengubah data; diambil sebelum pengguna
        // mengubah data lama di HP ini.
        if (_loggedIn()) _sync(quiet: true);
      default:
        break;
    }
  }

  void _failed({bool scheduleRetry = true}) {
    if (_disposed) return;
    _update((s) => s.copyWith(status: AutoSyncStatus.error));
    _retryTimer?.cancel();
    if (scheduleRetry) _retryTimer = Timer(_retryDelay, _sync);
  }

  /// Mencatat [syncedJson] sebagai isi yang kini sama di HP dan cloud.
  Future<void> _markSynced(SharedPreferences prefs, String syncedJson) async {
    final now = _clock();
    final base = _normalize(syncedJson);
    _baseJson = base;
    await prefs.setString(baseKey, base);
    await prefs.remove(uploadingKey);
    await prefs.setString(lastSyncKey, now.toIso8601String());
    await prefs.setBool(pendingKey, false);
    _update((s) => s.copyWith(status: AutoSyncStatus.synced, lastSyncedAt: now));
  }

  String? _userId() {
    try {
      return _repo.currentUserId;
    } catch (_) {
      return null;
    }
  }

  bool _loggedIn() {
    try {
      return _repo.isLoggedIn;
    } catch (_) {
      // Supabase belum diinisialisasi (mis. di widget test) = belum login.
      return false;
    }
  }

  /// Mengubah state hanya selama notifier masih hidup (aman dipanggil dari
  /// callback async yang selesai setelah layar ditutup).
  void _update(AutoSyncState Function(AutoSyncState) change) {
    if (!_disposed) state = change(state);
  }

  static String _localJson(SharedPreferences prefs) =>
      prefs.getString(HabitRepository.storageKey) ?? '[]';

  /// Bentuk baku untuk dibandingkan: data dari versi lama aplikasi mendapat
  /// field baru dengan nilai bawaannya, jadi pembaruan aplikasi tidak terlihat
  /// seperti perubahan data.
  static String _normalize(String json) {
    final habits = _decode(json);
    return habits == null ? json : _encode(habits);
  }

  /// `null` jika [json] rusak.
  static List<HabitModel>? _decode(String json) {
    try {
      final list = jsonDecode(json);
      if (list is! List) return null;
      return list
          .map((e) => HabitModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  static String _encode(List<HabitModel> habits) =>
      jsonEncode(habits.map((h) => h.toMap()).toList());
}

class _ResumeObserver extends WidgetsBindingObserver {
  _ResumeObserver(this.onResume);

  final VoidCallback onResume;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) onResume();
  }
}
