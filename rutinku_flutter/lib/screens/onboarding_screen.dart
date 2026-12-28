import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/today_notifier.dart';
import '../services/analytics_service.dart';
import '../services/notification_service.dart';
import '../services/onboarding_store.dart';
import '../theme/app_palette.dart';
import '../utils/date_id.dart';
import '../widgets/blocks/block_calendar.dart';
import '../widgets/blocks/block_check_button.dart';
import '../widgets/blocks/block_geometry.dart' show reduceMotion;
import '../widgets/calendar_sheet.dart';
import '../widgets/default_reminder_picker.dart';
import '../widgets/habit_card.dart';
import '../widgets/page_parts.dart';
import '../widgets/theme_mode_picker.dart';

/// `true` jika panduan awal belum pernah selesai. Diisi `main()` sebelum layar
/// pertama; bawaannya `false` supaya tes langsung masuk ke halaman tujuannya.
final onboardingPendingProvider = Provider<bool>((ref) => false);

/// Panduan awal: tiga halaman mengenalkan fitur, satu halaman mengatur
/// preferensi. Muncul sekali saat aplikasi pertama dibuka (juga setelah update
/// dari versi tanpa panduan) dan bisa dibuka lagi dari Milikku.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.next, this.notificationService});

  /// Halaman setelah panduan selesai. `null` = dibuka dari Milikku, cukup
  /// kembali ke sana.
  final WidgetBuilder? next;

  /// Dapat diganti di tes; default singleton NotificationService.
  final NotificationService? notificationService;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _pageCount = 4;

  final _pages = PageController();
  int _page = 0;
  bool _finishing = false;
  bool _askedPermission = false;

  late final NotificationService _notifications =
      widget.notificationService ?? NotificationService();

  bool get _isFirstRun => widget.next != null;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (reduceMotion(context)) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Tombol maju berganti arti di halaman terakhir. Ketukan saat halaman masih
  /// bergeser diabaikan, supaya ketukan ganda tidak melewati preferensi.
  void _advance() {
    if (((_pages.page ?? 0) - _page).abs() > 0.01) return;
    if (_page == _pageCount - 1) {
      _finish();
    } else {
      _goTo(_page + 1);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    await OnboardingStore.markDone();
    if (!mounted) return;
    final next = widget.next;
    if (next == null) {
      Navigator.of(context).pop();
      return;
    }
    // Yang melewati panduan tetap ditanya sekali, seperti sebelum ada panduan.
    if (!_askedPermission) unawaited(_notifications.requestPermission());
    unawaited(Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: next),
    ));
  }

  Future<bool?> _askPermission() {
    _askedPermission = true;
    return _notifications.requestPermission();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _pageCount - 1;
    return PopScope(
      // Tombol kembali Android mundur satu halaman dulu.
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_page - 1);
      },
      child: Scaffold(
        key: const Key('onboarding_screen'),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  _buildTopBar(isLast),
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (page) => setState(() => _page = page),
                      children: [
                        const _BlockDemoPage(),
                        const _CardDemoPage(),
                        const _InsightPage(),
                        _PreferencesPage(
                          loadStatus: _notifications.permissionStatus,
                          askPermission: _askPermission,
                        ),
                      ],
                    ),
                  ),
                  _buildBottomBar(isLast),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(bool isLast) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
        child: Row(
          children: [
            Expanded(child: _Steps(current: _page, total: _pageCount)),
            const SizedBox(width: 12),
            // Tetap memakai tempatnya di halaman terakhir, supaya penanda
            // langkah tidak melebar tiba-tiba.
            Visibility(
              visible: !isLast || !_isFirstRun,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: TextButton(
                key: const Key('onboarding_skip'),
                onPressed: _finish,
                child: Text(_isFirstRun ? 'Lewati' : 'Tutup'),
              ),
            ),
          ],
        ),
      );

  Widget _buildBottomBar(bool isLast) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Row(
          children: [
            if (_page > 0) ...[
              Expanded(
                child: OutlinedButton(
                  key: const Key('onboarding_back'),
                  onPressed: () => _goTo(_page - 1),
                  child: const Text('Kembali', textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: ElevatedButton(
                key: const Key('onboarding_next'),
                onPressed: _advance,
                child: Text(
                  !isLast
                      ? 'Lanjut'
                      : _isFirstRun
                          ? 'Mulai mencatat'
                          : 'Selesai',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      );
}

/// Penanda langkah: satu petak per halaman.
class _Steps extends StatelessWidget {
  const _Steps({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Langkah ${current + 1} dari $total',
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i <= current ? p.primary : p.blockEmpty,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Kerangka satu halaman. Bisa digulir, jadi tetap terbaca di HP mendatar dan
/// dengan huruf sistem besar.
class _GuidePage extends StatelessWidget {
  const _GuidePage({
    required this.title,
    required this.message,
    required this.children,
  });

  final String title;
  final String message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: text.headlineLarge),
          ),
          const SizedBox(height: 8),
          Text(message, style: text.bodyMedium),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }
}

/// Peragaan: menekan tombol check-in menaikkan balok hari ini.
class _BlockDemoPage extends ConsumerStatefulWidget {
  const _BlockDemoPage();

  @override
  ConsumerState<_BlockDemoPage> createState() => _BlockDemoPageState();
}

class _BlockDemoPageState extends ConsumerState<_BlockDemoPage>
    with AutomaticKeepAliveClientMixin {
  static const _target = 4;

  /// Rutinitas selesai pada 27 hari sebelumnya di papan contoh.
  static const _history = [
    1, 2, 0, 2, 3, 1, 2, //
    2, 3, 4, 1, 2, 3, 2,
    3, 4, 2, 3, 3, 4, 4,
    2, 4, 3, 4, 4, 3,
  ];

  bool _done = false;
  DateTime? _picked;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final done = _done ? _target : _target - 1;
    final days = [
      for (var i = 0; i < _history.length; i++)
        DaySummary(
          date: DateId.shift(today, i - _history.length),
          scheduled: _target,
          done: _history[i],
        ),
      DaySummary(date: today, scheduled: _target, done: done),
    ];

    return _GuidePage(
      title: 'Satu hari, satu balok',
      message: 'Setiap rutinitas yang selesai menaikkan balok hari itu. Coba '
          'tekan tombol di bawah.',
      children: [
        CalendarSheet(
          title: 'Contoh',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$done dari $_target',
                key: const Key('onboarding_demo_progress'),
                style: text.displaySmall,
              ),
              SizedBox(
                height: 190,
                child: BlockCalendar(
                  days: days,
                  selected: _picked ?? today,
                  onSelected: (date) => setState(() => _picked = date),
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    const Icon(Icons.water_drop_outlined),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text('Minum air', style: text.titleMedium),
                    ),
                    BlockCheckButton(
                      tapKey: const Key('onboarding_demo_check'),
                      done: _done,
                      label: _done
                          ? 'Batalkan selesai contoh "Minum air"'
                          : 'Tandai contoh "Minum air" selesai',
                      onPressed: () => setState(() {
                        _done = !_done;
                        _picked = null;
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          liveRegion: true,
          child: Text(
            _done
                ? 'Balok hari ini penuh dan berwarna toska: semua rutinitas '
                    'selesai.'
                : 'Balok ungu artinya baru sebagian yang selesai.',
            key: const Key('onboarding_demo_hint'),
            style: text.titleSmall,
          ),
        ),
      ],
    );
  }
}

/// Peragaan kartu rutinitas: tombolnya mencatat, kartunya membuka menu. Isi
/// menu baru muncul setelah kartunya diketuk, supaya letaknya diingat dari
/// mencoba, bukan dari membaca.
class _CardDemoPage extends StatefulWidget {
  const _CardDemoPage();

  @override
  State<_CardDemoPage> createState() => _CardDemoPageState();
}

class _CardDemoPageState extends State<_CardDemoPage>
    with AutomaticKeepAliveClientMixin {
  static const _target = 8;

  final _menuKey = GlobalKey();
  int _glasses = 6;
  bool _menuOpen = false;

  @override
  bool get wantKeepAlive => true;

  void _toggleMenu() {
    setState(() => _menuOpen = !_menuOpen);
    if (!_menuOpen) return;
    // Di HP kecil menunya muncul di bawah tepi layar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final menu = _menuKey.currentContext;
      if (menu == null || !menu.mounted) return;
      Scrollable.ensureVisible(
        menu,
        duration: reduceMotion(menu)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final text = Theme.of(context).textTheme;
    final done = _glasses >= _target;
    void drinkLess() => setState(() => _glasses--);

    return _GuidePage(
      title: 'Tombolnya mencatat, kartunya membuka menu',
      message: 'Coba dua-duanya di contoh ini.',
      children: [
        HabitCardFrame(
          key: const Key('onboarding_demo_card'),
          icon: Icons.water_drop_outlined,
          title: 'Contoh: minum air',
          details: [
            Semantics(
              liveRegion: true,
              child: Text(
                '$_glasses dari $_target gelas',
                key: const Key('onboarding_demo_glasses'),
                style: text.bodySmall,
              ),
            ),
          ],
          progress: _glasses / _target,
          onTap: _toggleMenu,
          button: BlockCheckButton(
            tapKey: const Key('onboarding_demo_add'),
            done: done,
            icon: Icons.add,
            label: done ? 'Kurangi contoh satu gelas' : 'Tambah contoh satu gelas',
            hint: done ? null : 'Tekan lama untuk mengurangi',
            onPressed: done ? drinkLess : () => setState(() => _glasses++),
            onLongPress: _glasses > 0 ? drinkLess : null,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          done
              ? 'Target tercapai. Salah tekan? Ketuk centangnya.'
              : 'Tekan + setiap minum satu gelas, tekan lama untuk mengurangi.',
          key: const Key('onboarding_demo_card_hint'),
          style: text.titleSmall,
        ),
        const SizedBox(height: 24),
        if (!_menuOpen)
          Text('Sekarang ketuk kartunya.', style: text.bodyMedium)
        else
          Column(
            key: _menuKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: const [
              SectionTitle('Isi menunya'),
              SizedBox(height: 14),
              _Feature(
                icon: Icons.camera_alt_outlined,
                title: 'Abadikan momen',
                message: 'Satu foto per hari, tersimpan di HP ini.',
              ),
              _Feature(
                icon: Icons.rate_review_outlined,
                title: 'Refleksi dan libur',
                message: 'Hari yang diliburkan tidak memutus hari beruntun.',
              ),
              _Feature(
                icon: Icons.edit_outlined,
                title: 'Edit',
                message: 'Atur target, jam pengingat, dan harinya, misalnya '
                    'Senin, Rabu, Jumat.',
              ),
            ],
          ),
      ],
    );
  }
}

/// Satu-satunya halaman berupa daftar. Ikonnya sama dengan ikon tab dan tombol
/// yang dijelaskan, supaya dikenali lagi di Beranda.
class _InsightPage extends StatelessWidget {
  const _InsightPage();

  @override
  Widget build(BuildContext context) => const _GuidePage(
        title: 'Lihat polanya',
        message: 'Catatanmu bisa dibaca kembali, dan ikut pindah saat kamu ganti '
            'HP.',
        children: [
          _Feature(
            icon: Icons.calendar_month_outlined,
            title: 'Kalender',
            message: 'Hasil setiap tanggal. Ketuk harinya untuk melengkapi '
                'yang terlewat dicatat.',
          ),
          _Feature(
            icon: Icons.bar_chart_rounded,
            title: 'Analitik',
            message: 'Rutinitas paling konsisten, hari yang sering terlewat, '
                'dan perbandingan dengan minggu lalu.',
          ),
          _Feature(
            icon: Icons.forum_outlined,
            title: 'Asisten',
            message: 'Rangkuman dan saran dari catatanmu, dihitung di HP '
                'tanpa internet.',
          ),
          _Feature(
            icon: Icons.cloud_sync_outlined,
            title: 'Cloud Sync',
            message: 'Rutinitas dan riwayatnya tersimpan otomatis ke akunmu.',
          ),
        ],
      );
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 24, color: AppPalette.of(context).primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleMedium),
                  const SizedBox(height: 2),
                  Text(message, style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Preferensi awal: tema, izin notifikasi, dan jam pengingat bawaan.
class _PreferencesPage extends StatelessWidget {
  const _PreferencesPage({
    required this.loadStatus,
    required this.askPermission,
  });

  final Future<bool?> Function() loadStatus;
  final Future<bool?> Function() askPermission;

  @override
  Widget build(BuildContext context) => _GuidePage(
        title: 'Atur sesuai kebiasaanmu',
        message: 'Semuanya bisa diganti lagi nanti di Milikku.',
        children: [
          const SectionTitle('Tema'),
          const SizedBox(height: 10),
          const ThemeModePicker(key: Key('onboarding_theme_picker')),
          const SizedBox(height: 24),
          const SectionTitle(
            'Notifikasi',
            detail: 'Dipakai hanya untuk pengingat rutinitas.',
          ),
          const SizedBox(height: 10),
          _PermissionStatus(load: loadStatus, ask: askPermission),
          const SizedBox(height: 24),
          const SectionTitle(
            'Jam pengingat untuk rutinitas baru',
            detail: 'Terisi otomatis saat menambah rutinitas, dan bisa diganti '
                'satu per satu.',
          ),
          const SizedBox(height: 8),
          const DefaultReminderPicker(),
        ],
      );
}

class _PermissionStatus extends StatefulWidget {
  const _PermissionStatus({required this.load, required this.ask});

  final Future<bool?> Function() load;
  final Future<bool?> Function() ask;

  @override
  State<_PermissionStatus> createState() => _PermissionStatusState();
}

class _PermissionStatusState extends State<_PermissionStatus>
    with AutomaticKeepAliveClientMixin {
  /// Izin bisa dinyalakan di Pengaturan HP selama panduan terbuka.
  late final AppLifecycleListener _lifecycle;

  bool? _granted;
  bool _asked = false;
  bool _asking = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final granted = await widget.load();
    if (mounted && !_asking) setState(() => _granted = granted);
  }

  Future<void> _ask() async {
    setState(() => _asking = true);
    final granted = await widget.ask();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _asked = true;
      _granted = granted;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AppPalette.of(context);
    if (_granted == true) {
      return Row(
        key: const Key('onboarding_permission_granted'),
        children: [
          Icon(Icons.check_circle_outline, color: p.success),
          const SizedBox(width: 10),
          const Expanded(child: Text('Notifikasi sudah diizinkan.')),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const Key('onboarding_permission_button'),
          onPressed: _asking ? null : _ask,
          icon: const Icon(Icons.notifications_outlined, size: 20),
          label: const Text('Izinkan notifikasi'),
        ),
        if (_asked && _granted == false)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Belum diizinkan, jadi pengingat tidak akan muncul. Kamu bisa '
                'mengaktifkannya nanti di Pengaturan HP, bagian Aplikasi, '
                'RutinKu, Notifikasi.',
                key: const Key('onboarding_permission_denied'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
      ],
    );
  }
}
