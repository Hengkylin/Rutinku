import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifiers/today_notifier.dart';
import '../services/analytics_service.dart';
import '../services/notification_service.dart';
import '../services/onboarding_store.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../utils/date_id.dart';
import '../widgets/blocks/block_calendar.dart';
import '../widgets/blocks/block_check_button.dart';
import '../widgets/blocks/block_geometry.dart' show reduceMotion;
import '../widgets/calendar_sheet.dart';
import '../widgets/default_reminder_picker.dart';
import '../widgets/guide_motion.dart';
import '../widgets/habit_card.dart';
import '../widgets/missed_days_chart.dart';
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

  /// Halaman terjauh yang sudah dibuka. Isi halaman baru beranimasi saat
  /// halamannya tiba, bukan saat baru mengintip dari tepi layar, dan tidak
  /// diulang saat pengguna kembali.
  int _furthest = 0;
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
                      onPageChanged: (page) => setState(() {
                        _page = page;
                        _furthest = math.max(_furthest, page);
                      }),
                      children: [
                        const _BlockDemoPage(),
                        _CardDemoPage(play: _furthest >= 1),
                        _InsightPage(play: _furthest >= 2),
                        _PreferencesPage(
                          play: _furthest >= 3,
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
            Expanded(
              child: _Steps(
                pages: _pages,
                current: _page,
                total: _pageCount,
              ),
            ),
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            const gap = 12.0;
            // "Kembali" sepertiga lebar. Tombolnya bergeser masuk dari kiri,
            // jadi "Lanjut" tidak menciut tiba-tiba di bawah jari.
            final back = (constraints.maxWidth - gap) / 3 + gap;
            return TweenAnimationBuilder<double>(
              tween: Tween(end: _page > 0 ? 1 : 0),
              duration: Duration(
                milliseconds: reduceMotion(context) ? 0 : 280,
              ),
              curve: Curves.easeOutCubic,
              builder: (context, shown, next) => Row(
                children: [
                  if (shown > 0)
                    ClipRect(
                      child: Align(
                        alignment: Alignment.centerRight,
                        widthFactor: shown,
                        child: Container(
                          width: back,
                          padding: const EdgeInsets.only(right: gap),
                          child: OutlinedButton(
                            key: const Key('onboarding_back'),
                            onPressed: () {
                              if (_page > 0) _goTo(_page - 1);
                            },
                            // Mengecil saat huruf sistem besar, bukan
                            // terpotong di tengah kata.
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Kembali'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(child: next!),
                ],
              ),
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
            );
          },
        ),
      );
}

/// Penanda langkah: satu petak per halaman, terisi mengikuti geseran halaman.
class _Steps extends StatelessWidget {
  const _Steps({
    required this.pages,
    required this.current,
    required this.total,
  });

  final PageController pages;
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Langkah ${current + 1} dari $total',
      child: AnimatedBuilder(
        animation: pages,
        builder: (context, _) {
          // Sebelum tata letak pertama, posisi halaman belum ada.
          final ready = pages.hasClients && pages.position.haveDimensions;
          final position = ready ? pages.page! : current.toDouble();
          return Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 6,
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: p.blockEmpty,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: FractionallySizedBox(
                      widthFactor: (position - i + 1).clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: ColoredBox(color: p.primary),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Kerangka satu halaman. Bisa digulir, jadi tetap terbaca di HP mendatar dan
/// dengan huruf sistem besar. Judul dan pesannya langsung terbaca; hanya isinya
/// yang beranimasi.
///
/// Halaman yang sudah dibuka tetap hidup, jadi hasil percobaan tidak hilang dan
/// animasinya tidak diulang saat pengguna kembali.
class _GuidePage extends StatefulWidget {
  const _GuidePage({
    required this.title,
    required this.message,
    required this.children,
  });

  final String title;
  final String message;
  final List<Widget> children;

  @override
  State<_GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<_GuidePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(widget.title, style: text.headlineLarge),
          ),
          const SizedBox(height: 8),
          Text(widget.message, style: text.bodyMedium),
          const SizedBox(height: 20),
          ...widget.children,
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

class _BlockDemoPageState extends ConsumerState<_BlockDemoPage> {
  static const _target = 4;

  /// Rutinitas selesai pada 27 hari sebelumnya di papan contoh.
  static const _history = [
    1, 2, 0, 2, 3, 1, 2, //
    2, 3, 4, 1, 2, 3, 2,
    3, 4, 2, 3, 3, 4, 4,
    2, 4, 3, 4, 4, 3,
  ];

  bool _done = false;
  bool _tried = false;
  DateTime? _picked;

  @override
  Widget build(BuildContext context) {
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
        SheetDrop(
          child: CalendarSheet(
            title: 'Contoh',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwapText(
                  '$done dari $_target',
                  key: const Key('onboarding_demo_progress'),
                  style: text.displaySmall,
                  announce: false,
                ),
                SizedBox(
                  height: 190,
                  child: BlockCalendar(
                    demo: true,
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
                      TapHint(
                        key: const Key('onboarding_hint_check'),
                        play: !_tried,
                        // Setelah papan baloknya selesai tumbuh.
                        delay: 1700,
                        inset: BlockCheckButton.faceInset,
                        child: BlockCheckButton(
                          tapKey: const Key('onboarding_demo_check'),
                          done: _done,
                          label: _done
                              ? 'Batalkan selesai contoh "Minum air"'
                              : 'Tandai contoh "Minum air" selesai',
                          onPressed: () => setState(() {
                            _tried = true;
                            _done = !_done;
                            _picked = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        AppearIn(
          order: 5,
          child: SwapText(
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
  const _CardDemoPage({required this.play});

  final bool play;

  @override
  State<_CardDemoPage> createState() => _CardDemoPageState();
}

class _CardDemoPageState extends State<_CardDemoPage> {
  static const _target = 8;

  final _menuKey = GlobalKey();
  int _glasses = 6;
  bool _menuOpen = false;
  bool _triedButton = false;
  bool _triedCard = false;

  void _drinkMore() => setState(() {
        _triedButton = true;
        _glasses++;
      });

  void _drinkLess() => setState(() {
        _triedButton = true;
        _glasses--;
      });

  void _toggleMenu() {
    setState(() {
      _triedCard = true;
      _menuOpen = !_menuOpen;
    });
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
    final text = Theme.of(context).textTheme;
    final done = _glasses >= _target;

    return _GuidePage(
      title: 'Tombolnya mencatat, kartunya membuka menu',
      message: 'Coba dua-duanya di contoh ini.',
      children: [
        AppearIn(
          play: widget.play,
          // Petunjuk mengetuk kartu menunggu tombolnya dicoba dulu.
          child: TapHint(
            key: const Key('onboarding_hint_card'),
            play: _triedButton && !_triedCard,
            delay: 700,
            radius: AppRadius.card,
            child: _buildCard(text, done),
          ),
        ),
        const SizedBox(height: 14),
        AppearIn(
          order: 1,
          play: widget.play,
          child: SwapText(
            done
                ? 'Target tercapai. Salah tekan? Ketuk centangnya.'
                : 'Tekan + setiap minum satu gelas, tekan lama untuk '
                    'mengurangi.',
            key: const Key('onboarding_demo_card_hint'),
            style: text.titleSmall,
            announce: false,
          ),
        ),
        const SizedBox(height: 24),
        if (!_menuOpen)
          AppearIn(
            order: 2,
            play: widget.play,
            child: Text('Sekarang ketuk kartunya.', style: text.bodyMedium),
          )
        else
          Column(
            key: _menuKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: const [
              AppearIn(child: SectionTitle('Isi menunya')),
              SizedBox(height: 14),
              AppearIn(
                order: 1,
                child: _Feature(
                  icon: Icons.camera_alt_outlined,
                  title: 'Abadikan momen',
                  message: 'Satu foto per hari, tersimpan di HP ini.',
                ),
              ),
              AppearIn(
                order: 2,
                child: _Feature(
                  icon: Icons.rate_review_outlined,
                  title: 'Refleksi dan libur',
                  message: 'Hari yang diliburkan tidak memutus hari beruntun.',
                ),
              ),
              AppearIn(
                order: 3,
                child: _Feature(
                  icon: Icons.edit_outlined,
                  title: 'Edit',
                  message: 'Atur target, jam pengingat, dan harinya, misalnya '
                      'Senin, Rabu, Jumat.',
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildCard(TextTheme text, bool done) =>
      TweenAnimationBuilder<double>(
        tween: Tween(end: _glasses / _target),
        duration: Duration(milliseconds: reduceMotion(context) ? 0 : 320),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) => HabitCardFrame(
          key: const Key('onboarding_demo_card'),
          icon: Icons.water_drop_outlined,
          title: 'Contoh: minum air',
          details: [
            SwapText(
              '$_glasses dari $_target gelas',
              key: const Key('onboarding_demo_glasses'),
              style: text.bodySmall,
            ),
          ],
          progress: progress,
          onTap: _toggleMenu,
          button: TapHint(
            key: const Key('onboarding_hint_add'),
            play: widget.play && !_triedButton,
            delay: 900,
            inset: BlockCheckButton.faceInset,
            child: BlockCheckButton(
              tapKey: const Key('onboarding_demo_add'),
              done: done,
              icon: Icons.add,
              label:
                  done ? 'Kurangi contoh satu gelas' : 'Tambah contoh satu gelas',
              hint: done ? null : 'Tekan lama untuk mengurangi',
              onPressed: done ? _drinkLess : _drinkMore,
              onLongPress: _glasses > 0 ? _drinkLess : null,
            ),
          ),
        ),
      );
}

/// Pola yang tumbuh dari catatan contoh, lalu tempat menemukannya di aplikasi.
/// Ikon daftarnya sama dengan ikon tab dan tombol yang dijelaskan, supaya
/// dikenali lagi di Beranda.
class _InsightPage extends StatelessWidget {
  const _InsightPage({required this.play});

  final bool play;

  /// Contoh jadwal terlewat, Senin sampai Minggu, dalam 28 hari.
  static const _missed = [1, 0, 1, 0, 4, 1, 2];

  static const _features = [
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
  ];

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    return _GuidePage(
      title: 'Lihat polanya',
      message: 'Catatanmu bisa dibaca kembali, dan ikut pindah saat kamu ganti '
          'HP.',
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0, end: still || play ? 1 : 0),
          duration: const Duration(milliseconds: 1200),
          builder: (context, growth, _) => MissedDaysChart(
            key: const Key('onboarding_demo_chart'),
            missed: _missed,
            barHeight: 64,
            growth: growth,
          ),
        ),
        const SizedBox(height: 14),
        // Kesimpulannya menunggu batangnya selesai dibandingkan.
        AppearIn(
          order: 13,
          play: play,
          child: Text(
            'Contoh: Jumat paling sering terlewat, 4 dari 4 kali.',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 24),
        for (final (i, feature) in _features.indexed)
          AppearIn(order: i + 1, play: play, child: feature),
      ],
    );
  }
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
    required this.play,
    required this.loadStatus,
    required this.askPermission,
  });

  final bool play;
  final Future<bool?> Function() loadStatus;
  final Future<bool?> Function() askPermission;

  Widget _section(int order, List<Widget> children) => AppearIn(
        order: order,
        play: play,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );

  @override
  Widget build(BuildContext context) => _GuidePage(
        title: 'Atur sesuai kebiasaanmu',
        message: 'Semuanya bisa diganti lagi nanti di Milikku.',
        children: [
          _section(0, const [
            SectionTitle('Tema'),
            SizedBox(height: 10),
            ThemeModePicker(key: Key('onboarding_theme_picker')),
            SizedBox(height: 24),
          ]),
          _section(1, [
            const SectionTitle(
              'Notifikasi',
              detail: 'Dipakai hanya untuk pengingat rutinitas.',
            ),
            const SizedBox(height: 10),
            _PermissionStatus(load: loadStatus, ask: askPermission),
            const SizedBox(height: 24),
          ]),
          _section(2, const [
            SectionTitle(
              'Jam pengingat untuk rutinitas baru',
              detail: 'Terisi otomatis saat menambah rutinitas, dan bisa '
                  'diganti satu per satu.',
            ),
            SizedBox(height: 8),
            DefaultReminderPicker(),
          ]),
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

class _PermissionStatusState extends State<_PermissionStatus> {
  /// Izin bisa dinyalakan di Pengaturan HP selama panduan terbuka.
  late final AppLifecycleListener _lifecycle;

  bool? _granted;
  bool _asked = false;
  bool _asking = false;

  /// Izinnya baru saja menyala di depan pengguna, bukan sudah dari awal.
  bool _justGranted = false;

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
    if (mounted && !_asking) setState(() => _setGranted(granted));
  }

  void _setGranted(bool? granted) {
    if (_granted == false && granted == true) _justGranted = true;
    _granted = granted;
  }

  Future<void> _ask() async {
    setState(() => _asking = true);
    final granted = await widget.ask();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _asked = true;
      _setGranted(granted);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    if (_granted == true) {
      // Setinggi tombol yang digantikannya, supaya isi di bawahnya diam.
      return ConstrainedBox(
        key: const Key('onboarding_permission_granted'),
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            BellSwing(
              play: _justGranted,
              child: Icon(
                Icons.notifications_active_outlined,
                color: p.success,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(child: Text('Notifikasi sudah diizinkan.')),
          ],
        ),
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
