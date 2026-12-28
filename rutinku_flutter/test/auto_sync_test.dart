import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/notifiers/auto_sync_notifier.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/notifiers/sync_notifier.dart';
import 'package:rutinku_flutter/notifiers/today_notifier.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:rutinku_flutter/screens/sync_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_sync_test.dart';

/// HabitNotifier palsu: membaca/menulis SharedPreferences langsung, tanpa
/// HabitRepository (tidak menyentuh plugin notifikasi).
class FakeHabitNotifier extends HabitNotifier {
  @override
  Future<List<HabitModel>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(HabitRepository.storageKey) ?? '[]');
  }

  /// Meniru perubahan lokal (tambah/centang/hapus): simpan + perbarui state.
  Future<void> save(List<HabitModel> habits) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(HabitRepository.storageKey, encode(habits));
    state = AsyncData(habits);
  }
}

/// AutoSyncNotifier dengan state tetap, untuk tes tampilan kartu.
class FixedAutoSyncNotifier extends AutoSyncNotifier {
  FixedAutoSyncNotifier(this.fixed);
  final AutoSyncState fixed;
  bool? enabledSetTo;

  @override
  AutoSyncState build() => fixed;

  @override
  Future<void> setEnabled(bool enabled) async {
    enabledSetTo = enabled;
    state = state.copyWith(
      enabled: enabled,
      status: enabled ? AutoSyncStatus.synced : AutoSyncStatus.off,
    );
  }
}

HabitModel habit(String id) => HabitModel(id: id, title: 'Rutinitas $id');

String encode(List<HabitModel> habits) =>
    jsonEncode(habits.map((h) => h.toMap()).toList());

List<HabitModel> decode(String json) => (jsonDecode(json) as List)
    .map((e) => HabitModel.fromMap(Map<String, dynamic>.from(e as Map)))
    .toList();

/// Memberi waktu untuk microtask, Future dan timer pendek di tes.
Future<void> wait([int ms = 20]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime(2026, 11, 26, 9, 30);
  late MockSyncRepository repo;
  var resyncCalls = 0;

  /// Isi cloud tiruan: dibaca oleh fetch, ditulis oleh backup.
  var cloudHabits = <HabitModel>[];

  setUp(() {
    resyncCalls = 0;
    repo = MockSyncRepository();
    when(() => repo.isLoggedIn).thenReturn(true);
    when(() => repo.currentUserId).thenReturn('user-a');
    when(() => repo.currentUserEmail).thenReturn('user@rutinku.com');
    cloudHabits = [];
    when(() => repo.fetchHabitsFromCloud())
        .thenAnswer((_) async => cloudHabits);
    when(() => repo.backupHabitsToCloud()).thenAnswer((_) async {
      final prefs = await SharedPreferences.getInstance();
      cloudHabits = decode(prefs.getString(HabitRepository.storageKey) ?? '[]');
      return true;
    });
  });

  Future<void> setLocal(List<HabitModel> habits,
      {Map<String, Object> extra = const {}}) async {
    SharedPreferences.setMockInitialValues({
      HabitRepository.storageKey: encode(habits),
      ...extra,
    });
  }

  ProviderContainer makeContainer() {
    final container = ProviderContainer(overrides: [
      syncRepositoryProvider.overrideWithValue(repo),
      habitNotifierProvider.overrideWith(FakeHabitNotifier.new),
      clockProvider.overrideWithValue(() => fixedNow),
      autoSyncDebounceProvider
          .overrideWithValue(const Duration(milliseconds: 30)),
      autoSyncRetryProvider.overrideWithValue(const Duration(milliseconds: 60)),
      autoSyncCancelRemindersProvider.overrideWithValue(() async {}),
      reminderResyncProvider.overrideWithValue(() async => resyncCalls++),
    ]);
    addTearDown(container.dispose);
    // autoDispose: tetap hidup selama didengarkan.
    container.listen(autoSyncProvider, (_, _) {});
    return container;
  }

  AutoSyncStatus statusOf(ProviderContainer c) =>
      c.read(autoSyncProvider).status;

  group('Sinkron otomatis - cek awal', () {
    test('belum login -> notLoggedIn, cloud tidak dihubungi', () async {
      await setLocal([habit('a')]);
      when(() => repo.isLoggedIn).thenReturn(false);
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.notLoggedIn);
      verifyNever(() => repo.fetchHabitsFromCloud());
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('sakelar dimatikan -> off, cloud tidak dihubungi', () async {
      await setLocal([habit('a')],
          extra: {AutoSyncNotifier.enabledKey: false});
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.off);
      expect(c.read(autoSyncProvider).enabled, isFalse);
      verifyNever(() => repo.fetchHabitsFromCloud());
    });

    test('HP kosong & cloud berisi -> restore otomatis tanpa backup',
        () async {
      await setLocal([]);
      final cloud = [habit('x'), habit('y')];
      when(() => repo.fetchHabitsFromCloud()).thenAnswer((_) async => cloud);
      final c = makeContainer();
      await wait(100);

      verifyNever(() => repo.backupHabitsToCloud());
      expect(statusOf(c), AutoSyncStatus.synced);
      final habits = await c.read(habitNotifierProvider.future);
      expect(habits.map((h) => h.id), ['x', 'y']);
    });

    test('HP berisi & cloud kosong -> backup + catat waktu sinkron',
        () async {
      await setLocal([habit('a')]);
      final c = makeContainer();
      await wait();

      verify(() => repo.backupHabitsToCloud()).called(1);
      expect(statusOf(c), AutoSyncStatus.synced);
      expect(c.read(autoSyncProvider).lastSyncedAt, fixedNow);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AutoSyncNotifier.lastSyncKey),
          fixedNow.toIso8601String());
      expect(prefs.getBool(AutoSyncNotifier.pendingKey), isFalse);
    });

    test('HP & cloud sama-sama kosong -> synced tanpa upload', () async {
      await setLocal([]);
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.synced);
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('data HP & cloud sama -> synced tanpa upload', () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a')]);
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.synced);
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('data berbeda & HP belum pernah sinkron -> conflict, cloud aman',
        () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('b')]);
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.conflict);
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('cloud tidak bisa dihubungi -> error', () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenThrow(Exception('Failed host lookup'));
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.error);
    });
  });

  group('Sinkron otomatis - sisi mana yang terbaru', () {
    final a = habit('a');
    final b = habit('b');
    final c1 = habit('c');
    final lastSync = {
      AutoSyncNotifier.lastSyncKey: DateTime(2026, 11, 20).toIso8601String(),
    };

    /// HP yang terakhir sinkron saat isinya [base].
    Map<String, Object> syncedWith(List<HabitModel> base,
            {bool pending = false}) =>
        {
          ...lastSync,
          AutoSyncNotifier.baseKey: encode(base),
          AutoSyncNotifier.pendingKey: pending,
        };

    Future<List<String>> localIds() async {
      final prefs = await SharedPreferences.getInstance();
      return decode(prefs.getString(HabitRepository.storageKey) ?? '[]')
          .map((h) => h.id)
          .toList();
    }

    List<String> cloudIds() => cloudHabits.map((h) => h.id).toList();

    void resume() {
      WidgetsBinding.instance
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }

    test('semua dihapus saat offline -> penghapusan dikirim, tidak hidup lagi',
        () async {
      await setLocal([], extra: syncedWith([a, b], pending: true));
      cloudHabits = [a, b];
      final c = makeContainer();
      await wait();

      expect(await localIds(), isEmpty);
      expect(cloudIds(), isEmpty);
      expect(statusOf(c), AutoSyncStatus.synced);
    });

    test('semua dihapus saat sakelar mati -> tetap tidak hidup lagi',
        () async {
      await setLocal([], extra: syncedWith([a, b]));
      cloudHabits = [a, b];
      makeContainer();
      await wait();

      expect(await localIds(), isEmpty);
      expect(cloudIds(), isEmpty);
    });

    test('hanya HP lain yang berubah -> data cloud diambil, bukan ditimpa',
        () async {
      await setLocal([a], extra: syncedWith([a]));
      cloudHabits = [a, b];
      final c = makeContainer();
      await wait(100);

      verifyNever(() => repo.backupHabitsToCloud());
      expect(await localIds(), ['a', 'b']);
      expect((await c.read(habitNotifierProvider.future)).length, 2);
      expect(resyncCalls, 1);
      expect(statusOf(c), AutoSyncStatus.synced);
    });

    test('HP ini dan HP lain sama-sama berubah -> conflict, tidak ada yang '
        'ditimpa', () async {
      await setLocal([a, c1], extra: syncedWith([a], pending: true));
      cloudHabits = [a, b];
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.conflict);
      expect(await localIds(), ['a', 'c']);
      expect(cloudIds(), ['a', 'b']);
    });

    test('versi lama (tanpa data pembanding): perubahan tertunda dikirim',
        () async {
      await setLocal([], extra: {
        ...lastSync,
        AutoSyncNotifier.pendingKey: true,
      });
      cloudHabits = [a];
      makeContainer();
      await wait();

      expect(await localIds(), isEmpty);
      expect(cloudIds(), isEmpty);
    });

    test('versi lama (tanpa data pembanding): berbeda tanpa perubahan '
        'tertunda -> conflict', () async {
      await setLocal([a], extra: lastSync);
      cloudHabits = [b];
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.conflict);
      expect(cloudIds(), ['b']);
    });

    test('field baru dari pembaruan aplikasi bukan perubahan data', () async {
      final old = a.toMap()..remove('scheduledDays');
      await setLocal([a], extra: {
        ...lastSync,
        AutoSyncNotifier.baseKey: jsonEncode([old]),
      });
      cloudHabits = [a, b];
      makeContainer();
      await wait(100);

      expect(await localIds(), ['a', 'b']);
    });

    test('HP baru, cek awal gagal -> percobaan ulang tidak mengosongkan cloud',
        () async {
      await setLocal([]);
      cloudHabits = [a, b];
      var calls = 0;
      when(() => repo.fetchHabitsFromCloud()).thenAnswer((_) async {
        if (++calls == 1) throw Exception('Failed host lookup');
        return cloudHabits;
      });
      final c = makeContainer();
      await wait();
      expect(statusOf(c), AutoSyncStatus.error);

      await wait(150);
      verifyNever(() => repo.backupHabitsToCloud());
      expect(cloudIds(), ['a', 'b']);
      expect(await localIds(), ['a', 'b']);
      expect(statusOf(c), AutoSyncStatus.synced);
    });

    test('JSON di HP rusak tidak pernah dikirim', () async {
      SharedPreferences.setMockInitialValues({
        HabitRepository.storageKey: '{rusak',
        ...syncedWith([a], pending: true),
      });
      cloudHabits = [a];
      makeContainer();
      await wait(100);

      verifyNever(() => repo.backupHabitsToCloud());
      expect(await localIds(), ['a']);
    });

    test('rutinitas dicentang selama menunggu cloud tidak tertimpa', () async {
      await setLocal([a], extra: syncedWith([a]));
      final gate = Completer<List<HabitModel>>();
      when(() => repo.fetchHabitsFromCloud()).thenAnswer((_) => gate.future);
      final c = makeContainer();
      await wait();
      final done = a.toggleCheckIn(fixedNow);
      await (c.read(habitNotifierProvider.notifier) as FakeHabitNotifier)
          .save([done]);
      gate.complete([a, b]);
      await wait();

      expect(statusOf(c), AutoSyncStatus.conflict);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(HabitRepository.storageKey), encode([done]));
    });

    test('dibuka lagi: perubahan dari HP lain diambil', () async {
      await setLocal([a], extra: syncedWith([a]));
      cloudHabits = [a];
      final c = makeContainer();
      await wait();
      cloudHabits = [a, b];

      resume();
      await wait(100);

      verifyNever(() => repo.backupHabitsToCloud());
      expect(await localIds(), ['a', 'b']);
      expect(statusOf(c), AutoSyncStatus.synced);
    });

    test('dibuka lagi saat offline: tetap synced, perubahan tetap terkirim '
        'nanti', () async {
      await setLocal([a], extra: syncedWith([a]));
      cloudHabits = [a];
      final c = makeContainer();
      await wait();
      when(() => repo.fetchHabitsFromCloud())
          .thenThrow(Exception('Failed host lookup'));

      resume();
      await wait();
      expect(statusOf(c), AutoSyncStatus.synced);

      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => cloudHabits);
      await (c.read(habitNotifierProvider.notifier) as FakeHabitNotifier)
          .save([a, c1]);
      await wait(100);
      expect(cloudIds(), ['a', 'c']);
    });

    test('balasan backup hilang di jalan bukan perubahan dari HP lain',
        () async {
      await setLocal([a], extra: syncedWith([a]));
      cloudHabits = [a];
      final c = makeContainer();
      await wait();
      var lost = true;
      when(() => repo.backupHabitsToCloud()).thenAnswer((_) async {
        final prefs = await SharedPreferences.getInstance();
        cloudHabits = decode(prefs.getString(HabitRepository.storageKey)!);
        if (lost) throw Exception('Connection closed');
        return true;
      });
      final notifier =
          c.read(habitNotifierProvider.notifier) as FakeHabitNotifier;
      await notifier.save([a, b]);
      await wait(45);
      expect(statusOf(c), AutoSyncStatus.error);

      lost = false;
      await notifier.save([a, b, c1]);
      await wait(150);
      expect(statusOf(c), AutoSyncStatus.synced);
      expect(cloudIds(), ['a', 'b', 'c']);
    });

    test('perubahan selama backup berjalan dikirim menyusul', () async {
      await setLocal([a], extra: syncedWith([a]));
      cloudHabits = [a];
      final c = makeContainer();
      await wait();
      final notifier =
          c.read(habitNotifierProvider.notifier) as FakeHabitNotifier;
      when(() => repo.lastSyncedJson).thenAnswer((_) => encode(cloudHabits));
      when(() => repo.backupHabitsToCloud()).thenAnswer((_) async {
        final prefs = await SharedPreferences.getInstance();
        cloudHabits = decode(prefs.getString(HabitRepository.storageKey)!);
        if (cloudHabits.length == 2) await notifier.save([a, b, c1]);
        return true;
      });
      await notifier.save([a, b]);
      await wait(200);

      expect(cloudIds(), ['a', 'b', 'c']);
      expect(await localIds(), ['a', 'b', 'c']);
      expect(statusOf(c), AutoSyncStatus.synced);
    });

    test('perubahan selama Backup manual tidak hilang', () async {
      await setLocal([a], extra: syncedWith([a]));
      cloudHabits = [a];
      final c = makeContainer();
      await wait();
      // Yang sampai ke cloud [a], tetapi HP sudah berisi [a, b].
      when(() => repo.lastSyncedJson).thenReturn(encode([a]));
      await setLocal([a, b], extra: syncedWith([a]));

      await c.read(autoSyncProvider.notifier).recordManualSync();
      expect(statusOf(c), AutoSyncStatus.pending);
      await wait(100);
      expect(cloudIds(), ['a', 'b']);
      expect(await localIds(), ['a', 'b']);
    });

    test('logout selama menunggu cloud: data akun lama tidak ditulis lagi',
        () async {
      await setLocal([], extra: {AutoSyncNotifier.ownerKey: 'user-a'});
      final gate = Completer<List<HabitModel>>();
      when(() => repo.fetchHabitsFromCloud()).thenAnswer((_) => gate.future);
      final c = makeContainer();
      await wait();
      await c.read(autoSyncProvider.notifier).prepareLogout();
      gate.complete([a, b]);
      await wait();

      expect(await localIds(), isEmpty);
      verifyNever(() => repo.backupHabitsToCloud());
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(AutoSyncNotifier.baseKey), isFalse);
    });
  });

  group('Sinkron otomatis - perubahan lokal', () {
    test('perubahan -> pending, lalu backup setelah jeda', () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a')]);
      final c = makeContainer();
      await wait();
      expect(statusOf(c), AutoSyncStatus.synced);

      await (c.read(habitNotifierProvider.notifier) as FakeHabitNotifier)
          .save([habit('a'), habit('b')]);
      expect(statusOf(c), AutoSyncStatus.pending);
      verifyNever(() => repo.backupHabitsToCloud());

      await wait(100);
      verify(() => repo.backupHabitsToCloud()).called(1);
      expect(statusOf(c), AutoSyncStatus.synced);
    });

    test('beberapa perubahan beruntun -> hanya 1 upload', () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a')]);
      final c = makeContainer();
      await wait();

      final notifier =
          c.read(habitNotifierProvider.notifier) as FakeHabitNotifier;
      await notifier.save([habit('a'), habit('b')]);
      await notifier.save([habit('a'), habit('b'), habit('c')]);
      await notifier.save([habit('c')]);

      await wait(100);
      verify(() => repo.backupHabitsToCloud()).called(1);
      expect(statusOf(c), AutoSyncStatus.synced);
    });

    test('backup gagal -> error, dicoba lagi otomatis sampai berhasil',
        () async {
      await setLocal([habit('a')]);
      var calls = 0;
      when(() => repo.backupHabitsToCloud()).thenAnswer((_) async {
        calls++;
        if (calls == 1) throw Exception('offline');
        return true;
      });
      final c = makeContainer();
      await wait();
      expect(statusOf(c), AutoSyncStatus.error);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AutoSyncNotifier.pendingKey), isTrue);

      await wait(120);
      expect(calls, 2);
      expect(statusOf(c), AutoSyncStatus.synced);
      expect(prefs.getBool(AutoSyncNotifier.pendingKey), isFalse);
    });

    test('saat conflict, perubahan lokal tidak meng-upload', () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('b')]);
      final c = makeContainer();
      await wait();
      expect(statusOf(c), AutoSyncStatus.conflict);

      await (c.read(habitNotifierProvider.notifier) as FakeHabitNotifier)
          .save([habit('a'), habit('c')]);
      await wait(100);

      expect(statusOf(c), AutoSyncStatus.conflict);
      verifyNever(() => repo.backupHabitsToCloud());
    });
  });

  group('Sinkron otomatis - API untuk UI', () {
    test('setEnabled(false) -> off, tersimpan, perubahan tidak di-upload',
        () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a')]);
      final c = makeContainer();
      await wait();

      await c.read(autoSyncProvider.notifier).setEnabled(false);
      expect(statusOf(c), AutoSyncStatus.off);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AutoSyncNotifier.enabledKey), isFalse);

      await (c.read(habitNotifierProvider.notifier) as FakeHabitNotifier)
          .save([habit('a'), habit('b')]);
      await wait(100);
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('setEnabled(true) menjalankan cek awal lagi', () async {
      await setLocal([habit('a')],
          extra: {AutoSyncNotifier.enabledKey: false});
      final c = makeContainer();
      await wait();
      expect(statusOf(c), AutoSyncStatus.off);

      await c.read(autoSyncProvider.notifier).setEnabled(true);
      await wait();
      expect(c.read(autoSyncProvider).enabled, isTrue);
      expect(statusOf(c), AutoSyncStatus.synced);
      verify(() => repo.backupHabitsToCloud()).called(1);
    });

    test('recordManualSync menyelesaikan conflict', () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('b')]);
      final c = makeContainer();
      await wait();
      expect(statusOf(c), AutoSyncStatus.conflict);

      await c.read(autoSyncProvider.notifier).recordManualSync();
      expect(statusOf(c), AutoSyncStatus.synced);
      expect(c.read(autoSyncProvider).lastSyncedAt, fixedNow);
    });

    test('syncNow tidak meng-upload saat conflict', () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('b')]);
      final c = makeContainer();
      await wait();

      await c.read(autoSyncProvider.notifier).syncNow();
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('syncNow tidak upload ulang data yang sudah sama', () async {
      await setLocal([habit('a')]);
      final c = makeContainer();
      await wait();
      verify(() => repo.backupHabitsToCloud()).called(1);

      await c.read(autoSyncProvider.notifier).syncNow();
      verifyNever(() => repo.backupHabitsToCloud());
      expect(statusOf(c), AutoSyncStatus.synced);
    });
  });

  group('Data lokal per akun', () {
    String? stored(SharedPreferences prefs, String key) => prefs.getString(key);
    String stash(String key, String uid) => AutoSyncNotifier.stashKey(key, uid);
    const habitsKey = HabitRepository.storageKey;

    test('data tanpa pemilik (versi lama) dianggap milik akun yang login',
        () async {
      await setLocal([habit('a')]);
      makeContainer();
      await wait();

      final prefs = await SharedPreferences.getInstance();
      expect(stored(prefs, AutoSyncNotifier.ownerKey), 'user-a');
      expect(decode(stored(prefs, habitsKey)!).single.id, 'a');
    });

    test('login akun lain: data akun lama disimpan, data cloud dipulihkan',
        () async {
      await setLocal([habit('b1')], extra: {
        AutoSyncNotifier.ownerKey: 'user-b',
        AutoSyncNotifier.lastSyncKey: DateTime(2026, 11, 20).toIso8601String(),
      });
      final cloudA = [habit('a1')];
      when(() => repo.fetchHabitsFromCloud()).thenAnswer((_) async => cloudA);
      final c = makeContainer();
      await wait(100);

      // Data akun B tidak pernah dikirim ke cloud akun A.
      verifyNever(() => repo.backupHabitsToCloud());
      expect(statusOf(c), AutoSyncStatus.synced);
      final habits = await c.read(habitNotifierProvider.future);
      expect(habits.map((h) => h.id), ['a1']);

      final prefs = await SharedPreferences.getInstance();
      expect(stored(prefs, AutoSyncNotifier.ownerKey), 'user-a');
      expect(decode(stored(prefs, stash(habitsKey, 'user-b'))!).single.id,
          'b1');
      expect(prefs.containsKey(stash(AutoSyncNotifier.lastSyncKey, 'user-b')),
          isTrue);
    });

    test('login akun lain tetap aman walau sinkron otomatis mati', () async {
      await setLocal([habit('b1')], extra: {
        AutoSyncNotifier.ownerKey: 'user-b',
        AutoSyncNotifier.enabledKey: false,
      });
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.off);
      expect(await c.read(habitNotifierProvider.future), isEmpty);
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('akun lama login lagi: datanya dikembalikan dari simpanan',
        () async {
      await setLocal([habit('b1')], extra: {
        AutoSyncNotifier.ownerKey: 'user-b',
        stash(habitsKey, 'user-a'): encode([habit('a1'), habit('a2')]),
        stash(AutoSyncNotifier.lastSyncKey, 'user-a'):
            DateTime(2026, 11, 20).toIso8601String(),
      });
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a1'), habit('a2')]);
      final c = makeContainer();
      await wait();

      expect(statusOf(c), AutoSyncStatus.synced);
      verifyNever(() => repo.backupHabitsToCloud());
      final habits = await c.read(habitNotifierProvider.future);
      expect(habits.map((h) => h.id), ['a1', 'a2']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(stash(habitsKey, 'user-a')), isFalse);
      expect(decode(stored(prefs, stash(habitsKey, 'user-b'))!).single.id,
          'b1');
    });

    test('logout: data disimpan untuk akun ini dan layar dikosongkan',
        () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a')]);
      final c = makeContainer();
      await wait();

      await c.read(autoSyncProvider.notifier).prepareLogout();
      await wait();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(habitsKey), isFalse);
      expect(prefs.containsKey(AutoSyncNotifier.ownerKey), isFalse);
      expect(decode(stored(prefs, stash(habitsKey, 'user-a'))!).single.id,
          'a');
      expect(await c.read(habitNotifierProvider.future), isEmpty);
      verifyNever(() => repo.backupHabitsToCloud());
    });

    test('logout dengan perubahan tertunda: dikirim dulu sebelum disimpan',
        () async {
      await setLocal([habit('a')]);
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a')]);
      final c = makeContainer();
      await wait();

      await (c.read(habitNotifierProvider.notifier) as FakeHabitNotifier)
          .save([habit('a'), habit('b')]);
      expect(statusOf(c), AutoSyncStatus.pending);

      await c.read(autoSyncProvider.notifier).prepareLogout();
      verify(() => repo.backupHabitsToCloud()).called(1);
      final prefs = await SharedPreferences.getInstance();
      expect(decode(stored(prefs, stash(habitsKey, 'user-a'))!).length, 2);
      expect(prefs.getBool(stash(AutoSyncNotifier.pendingKey, 'user-a')),
          isFalse);
    });
  });

  group('Pengingat disusun ulang setelah data diganti (project review)', () {
    test('restore otomatis di HP kosong menjadwalkan pengingat', () async {
      await setLocal([]);
      final cloud = [habit('x')];
      when(() => repo.fetchHabitsFromCloud()).thenAnswer((_) async => cloud);
      makeContainer();
      await wait(100);

      expect(resyncCalls, 1);
    });

    test('login akun lain menyusun ulang pengingat akun itu', () async {
      await setLocal([habit('b1')], extra: {
        AutoSyncNotifier.ownerKey: 'user-b',
        AutoSyncNotifier.stashKey(HabitRepository.storageKey, 'user-a'):
            encode([habit('a1')]),
      });
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a1')]);
      makeContainer();
      await wait();

      expect(resyncCalls, 1);
    });

    test('akun & data sama: pengingat tidak diubah', () async {
      await setLocal([habit('a')], extra: {AutoSyncNotifier.ownerKey: 'user-a'});
      when(() => repo.fetchHabitsFromCloud())
          .thenAnswer((_) async => [habit('a')]);
      makeContainer();
      await wait();

      expect(resyncCalls, 0);
    });
  });

  group('Muat ulang setelah restore (invalidate)', () {
    // Regresi: restore otomatis memanggil ref.invalidate(habitNotifierProvider)
    // saat Dashboard sudah tampil. Riverpod memakai ulang instance notifier,
    // sehingga field `late final` yang diisi di build() melempar
    // LateInitializationError ("has already been initialized").
    test('HabitNotifier asli bisa di-invalidate berulang kali', () async {
      await setLocal([habit('a')]);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(habitNotifierProvider, (_, _) {});

      expect((await c.read(habitNotifierProvider.future)).length, 1);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          HabitRepository.storageKey, encode([habit('x'), habit('y')]));
      c.invalidate(habitNotifierProvider);
      final reloaded = await c.read(habitNotifierProvider.future);

      expect(reloaded.map((h) => h.id), ['x', 'y']);
      expect(c.read(habitNotifierProvider).hasError, isFalse);

      c.invalidate(habitNotifierProvider);
      expect((await c.read(habitNotifierProvider.future)).length, 2);
    });

    test('SyncNotifier asli bisa dibangun ulang', () async {
      final c = ProviderContainer(overrides: [
        syncRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(c.dispose);
      c.listen(syncNotifierProvider, (_, _) {});
      c.read(syncNotifierProvider);

      c.invalidate(syncNotifierProvider);
      c.read(syncNotifierProvider);
      await c.read(syncNotifierProvider.notifier).fetchData();

      expect(c.read(syncNotifierProvider).hasError, isFalse);
    });
  });

  group('Kartu Sinkron otomatis di SyncScreen', () {
    Future<FixedAutoSyncNotifier> pumpCard(
        WidgetTester tester, AutoSyncState state) async {
      final fake = FixedAutoSyncNotifier(state);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          syncRepositoryProvider.overrideWithValue(repo),
          autoSyncProvider.overrideWith(() => fake),
        ],
        child: const MaterialApp(home: SyncScreen()),
      ));
      await tester.pump();
      return fake;
    }

    testWidgets('menampilkan waktu sinkron terakhir', (tester) async {
      await pumpCard(
        tester,
        AutoSyncState(status: AutoSyncStatus.synced, lastSyncedAt: fixedNow),
      );
      expect(find.byKey(const Key('auto_sync_card')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('auto_sync_status_text')))
            .data,
        contains('26/11 09:30'),
      );
    });

    testWidgets('conflict menampilkan pesan pilihan', (tester) async {
      await pumpCard(
          tester, const AutoSyncState(status: AutoSyncStatus.conflict));
      expect(find.byKey(const Key('auto_sync_conflict_text')), findsOneWidget);
      expect(find.text('Perlu dipilih: data HP dan cloud berbeda'),
          findsOneWidget);
    });

    testWidgets('sakelar mematikan sinkron otomatis', (tester) async {
      final fake = await pumpCard(
          tester, const AutoSyncState(status: AutoSyncStatus.synced));
      await tester.tap(find.byKey(const Key('auto_sync_switch')));
      await tester.pump();

      expect(fake.enabledSetTo, isFalse);
      expect(find.text('Mati · gunakan Backup / Restore manual'),
          findsOneWidget);
    });
  });
}
