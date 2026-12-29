import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/auto_sync_notifier.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/profile_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../services/analytics_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../utils/camera_helper.dart';
import '../utils/date_id.dart';
import '../widgets/add_habit_bottom_sheet.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/blocks/block_calendar.dart';
import '../widgets/blocks/block_figure.dart';
import '../widgets/calendar_sheet.dart';
import '../widgets/habit_actions.dart';
import '../widgets/habit_card.dart';
import '../widgets/page_parts.dart';
import 'reminder_screen.dart';
import 'sync_screen.dart';
import 'template_screen.dart';

/// Gaya status bar Dashboard: latar transparan dengan ikon yang terbaca di
/// tema aktif (gelap di latar terang, terang di latar gelap).
SystemUiOverlayStyle dashboardStatusBarStyle(Brightness brightness) =>
    AppTheme.statusBarStyle(brightness);

/// Tab "Tugas". Urutannya mengikuti pertanyaan pengguna setiap membuka
/// aplikasi: berapa yang sudah selesai hari ini, bagaimana 28 hari terakhir,
/// lalu daftar yang masih harus dikerjakan.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitState = ref.watch(habitNotifierProvider);
    // Tanggal aktif; berganti otomatis saat lewat 00:00 / aplikasi dibuka lagi.
    final today = ref.watch(todayProvider);

    final habits = habitState.value ?? const <HabitModel>[];
    // Yang tidak dijadwalkan hari ini tetap tampil, di bawah daftar.
    final ordered = [
      ...habits.where((h) => h.isScheduledOn(today)),
      ...habits.where((h) => !h.isScheduledOn(today)),
    ];
    // Hitungan yang sama dengan balok hari ini: rutinitas yang diliburkan
    // atau tidak dijadwalkan bukan target.
    final summary = AnalyticsService(habits, now: today).daySummary(today);

    const topBar = _TopBar();
    Widget hero(double sceneHeight, {required bool compact}) => habits.isEmpty
        ? const SizedBox.shrink()
        : _ProgressHero(
            habits: habits,
            today: today,
            done: summary.done,
            total: summary.scheduled,
            sceneHeight: sceneHeight,
            compact: compact,
          );
    void addHabit() => _addHabit(context);
    // Daftar kosong punya tombolnya sendiri di tengah layar.
    final isEmpty = habitState.hasValue && habits.isEmpty;
    final titleRow = _ListTitle(onAdd: isEmpty ? null : addHabit);
    final list = _HabitSliver(
      state: habitState,
      ordered: ordered,
      onAdd: addHabit,
    );

    // Halaman ini tidak punya AppBar, jadi gaya status bar harus diatur
    // sendiri agar ikonnya terbaca di kedua tema.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dashboardStatusBarStyle(Theme.of(context).brightness),
      child: Scaffold(
        body: SafeArea(
          // Layout adaptif (P8):
          // - lebar >= 720, atau >= 600 tetapi pendek (HP landscape): dua
          //   panel, ringkasan di kiri dan daftar di kanan;
          // - selain itu: satu kolom yang menggulir bersama, lebar maks 720.
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              // Batas tinggi ikut ukuran huruf sistem: huruf besar membuat
              // ringkasan lebih tinggi, jadi layar lebih cepat dianggap pendek.
              final isShort =
                  height < MediaQuery.textScalerOf(context).scale(560);

              if (width >= 720 || (width >= 600 && isShort)) {
                final paneWidth = width >= 1000 ? 440.0 : width * 0.44;
                return Row(
                  key: const Key('dashboard_two_pane'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: paneWidth,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            topBar,
                            // Di HP landscape balok mengecil agar seluruh
                            // ringkasan terlihat tanpa menggulir.
                            hero(
                              isShort
                                  ? (height - 220).clamp(130.0, 200.0)
                                  : (height - 290)
                                      .clamp(170.0, paneWidth * 0.68),
                              compact: isShort,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: CustomScrollView(
                        slivers: [SliverToBoxAdapter(child: titleRow), list],
                      ),
                    ),
                  ],
                );
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: CustomScrollView(
                    key: Key(
                      isShort ? 'dashboard_compact_scroll' : 'dashboard_scroll',
                    ),
                    slivers: [
                      const SliverToBoxAdapter(child: topBar),
                      SliverToBoxAdapter(
                        child: hero(
                          // Paling banyak seperempat layar, supaya rutinitas
                          // yang harus dikerjakan tidak terdorong ke bawah.
                          isShort ? 130 : (height * 0.24).clamp(170.0, 300.0),
                          compact: isShort,
                        ),
                      ),
                      SliverToBoxAdapter(child: titleRow),
                      list,
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _addHabit(BuildContext context) async {
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (context) => const TemplateScreen()),
    );
    if (!context.mounted) return;

    if (result is Map) {
      AddHabitBottomSheet.show(
        context,
        initialTitle: result['title'] as String?,
        initialCategory: result['category'] as String?,
      );
    } else if (result == 'custom') {
      AddHabitBottomSheet.show(context);
    }
  }
}

/// Sapaan, tombol Cloud Sync, dan tombol Pengingat.
class _TopBar extends ConsumerWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    void open(Widget screen) => Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => screen),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
      child: Row(
        children: [
          // Expanded: sapaan panjang / huruf besar / panel sempit turun
          // baris, bukan overflow (P8).
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${greetingFor(ref.read(clockProvider)())},',
                  key: const Key('dashboard_greeting'),
                  style: text.bodySmall,
                ),
                const SizedBox(height: 1),
                Text(
                  greetingHeadline(ref.watch(greetingNameProvider).value),
                  key: const Key('dashboard_greeting_name'),
                  style: text.titleLarge,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Stack(
            children: [
              IconButton(
                key: const Key('dashboard_sync_button'),
                tooltip: 'Cloud Sync',
                icon: const Icon(Icons.cloud_sync_outlined, size: 24),
                onPressed: () => open(const SyncScreen()),
              ),
              Positioned(
                top: 9,
                right: 8,
                child: IgnorePointer(
                  child: _AutoSyncDot(status: ref.watch(autoSyncProvider).status),
                ),
              ),
            ],
          ),
          IconButton(
            key: const Key('dashboard_reminder_button'),
            tooltip: 'Pengingat',
            icon: const Icon(Icons.notifications_outlined, size: 24),
            onPressed: () => open(const ReminderScreen()),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan hari ini dan kalender balok 28 hari terakhir di atas lembar
/// kalender.
class _ProgressHero extends StatefulWidget {
  const _ProgressHero({
    required this.habits,
    required this.today,
    required this.done,
    required this.total,
    required this.sceneHeight,
    required this.compact,
  });

  final List<HabitModel> habits;
  final DateTime today;
  final int done;
  final int total;
  final double sceneHeight;

  /// Layar pendek: angka lebih kecil dan tanpa petunjuk balok, supaya
  /// rutinitas pertama tetap terlihat.
  final bool compact;

  @override
  State<_ProgressHero> createState() => _ProgressHeroState();
}

class _ProgressHeroState extends State<_ProgressHero> {
  /// `null` = ikuti hari ini, juga setelah lewat tengah malam.
  DateTime? _picked;

  late List<DaySummary> _days = _summaries();

  List<DaySummary> _summaries() =>
      AnalyticsService(widget.habits, now: widget.today)
          .recentDays(BlockCalendar.dayCount);

  @override
  void didUpdateWidget(_ProgressHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.today != widget.today) _picked = null;
    if (oldWidget.habits != widget.habits || oldWidget.today != widget.today) {
      _days = _summaries();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final selected = _picked ?? widget.today;
    final day = _days.firstWhere(
      (d) => d.date == selected,
      orElse: () => _days.last,
    );
    final allDone = widget.total > 0 && widget.done == widget.total;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: CalendarSheet(
        title: DateId.dayMonth(widget.today),
        titleKey: const Key('dashboard_date'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wrap: keterangan turun ke bawah angka saat huruf sistem besar.
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              children: [
                Text(
                  widget.total == 0
                      ? 'Tidak ada jadwal'
                      : '${widget.done} dari ${widget.total}',
                  key: const Key('dashboard_progress'),
                  style: widget.total == 0
                      ? text.headlineMedium
                      : widget.compact
                          ? text.displaySmall
                          : text.displayMedium,
                ),
                Padding(
                  padding: EdgeInsets.only(bottom: widget.total == 0 ? 2 : 6),
                  child: Text(
                    widget.total == 0
                        ? 'hari ini'
                        : allDone
                            ? 'semua selesai hari ini'
                            : 'selesai hari ini',
                    style: text.titleMedium,
                  ),
                ),
              ],
            ),
            SizedBox(
              height: widget.sceneHeight,
              child: BlockCalendar(
                days: _days,
                selected: day.date,
                onSelected: (date) => setState(
                  () => _picked = date == widget.today ? null : date,
                ),
              ),
            ),
            // Hari ini sudah disebut di atas; baris ini untuk hari yang diketuk.
            if (!widget.compact || _picked != null)
              Container(
                constraints: const BoxConstraints(minHeight: 30),
                alignment: Alignment.bottomLeft,
                child: _picked == null
                    ? Text(
                        'Ketuk atau geser baloknya',
                        key: const Key('dashboard_day_detail'),
                        style: text.bodySmall,
                      )
                    : ExcludeSemantics(
                        child: Text(
                          BlockCalendar.describe(day, widget.today),
                          key: const Key('dashboard_day_detail'),
                          style: text.titleSmall,
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Judul daftar dan tombol tambah. Tombolnya tidak melayang, supaya tidak
/// menutupi tombol check-in di kartu.
class _ListTitle extends StatelessWidget {
  const _ListTitle({required this.onAdd});

  /// `null` = tanpa tombol tambah.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Row(
        children: [
          const Expanded(child: SectionTitle('Kebiasaan hari ini')),
          if (onAdd != null) ...[
            const SizedBox(width: 8),
            OutlinedButton.icon(
              key: const Key('dashboard_add_button'),
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('Tambah', semanticsLabel: 'Tambah rutinitas'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Daftar rutinitas beserta keadaan memuat, gagal, dan kosong.
class _HabitSliver extends ConsumerWidget {
  const _HabitSliver({
    required this.state,
    required this.ordered,
    required this.onAdd,
  });

  final AsyncValue<List<HabitModel>> state;
  final List<HabitModel> ordered;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return state.when(
      loading: () => const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: CircularProgressIndicator(
              semanticsLabel: 'Memuat rutinitas',
            ),
          ),
        ),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: StateMessage.error(
          message: errorText(error),
          onRetry: () => ref.read(habitNotifierProvider.notifier).retryFetch(),
        ),
      ),
      data: (habits) {
        if (habits.isEmpty) {
          return SliverToBoxAdapter(
            child: StateMessage(
              figure: const BlockFigure.steps([0, 0.35, 0.7, 1], size: 190),
              title: 'Belum ada rutinitas.\nYuk, buat kebiasaan pertamamu!',
              message: 'Pilih dari templat atau tulis sendiri. Satu dulu juga '
                  'cukup.',
              action: ElevatedButton.icon(
                key: const Key('dashboard_first_habit_button'),
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Pilih rutinitas pertama'),
              ),
            ),
          );
        }
        final titles = {for (final h in habits) h.id: h.title};
        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          sliver: SliverList.builder(
            key: const Key('dashboard_habit_list'),
            itemCount: ordered.length,
            itemBuilder: (context, index) => _buildItem(
              context,
              ref,
              ordered[index],
              titles[ordered[index].parentHabitId],
            ),
          ),
        );
      },
    );
  }

  Widget _buildItem(
    BuildContext context,
    WidgetRef ref,
    HabitModel habit,
    String? parentName,
  ) {
    final p = AppPalette.of(context);
    return Dismissible(
      key: Key(habit.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: HabitCard.gap),
        decoration: BoxDecoration(
          color: p.dangerFill,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Icon(Icons.delete_outline, color: p.onDangerFill),
            const SizedBox(width: 8),
            Text(
              'Hapus',
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: p.onDangerFill),
            ),
          ],
        ),
      ),
      onDismissed: (_) => deleteHabitWithUndo(context, ref, habit),
      child: HabitCard(
        habit: habit,
        parentName: parentName,
        onToggle: () => _toggleCheckIn(context, ref, habit),
        onOpenMenu: () => showHabitMenu(
          context,
          ref,
          habit,
          onCaptureMoment: () => _captureMoment(context, ref, habit),
        ),
      ),
    );
  }

  /// Check-in / batal check-in dengan umpan balik (P8): SnackBar singkat saat
  /// berhasil, SnackBar merah saat gagal (status dikembalikan oleh notifier).
  Future<void> _toggleCheckIn(
    BuildContext context,
    WidgetRef ref,
    HabitModel habit,
  ) async {
    final today = ref.read(todayProvider);
    try {
      await ref
          .read(habitNotifierProvider.notifier)
          .toggleCheckIn(habit.id, today);
      if (!context.mounted) return;
      final updated = ref
          .read(habitNotifierProvider)
          .value
          ?.where((h) => h.id == habit.id)
          .firstOrNull;
      final done = updated?.isCompletedOn(today) ?? false;
      showAppSnackBar(
        context,
        done
            ? '"${habit.title}" selesai hari ini'
            : 'Check-in "${habit.title}" dibatalkan',
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      if (!context.mounted) return;
      showAppSnackBar(context, errorText(e), isError: true);
    }
  }

  Future<void> _captureMoment(
    BuildContext context,
    WidgetRef ref,
    HabitModel habit,
  ) async {
    final result = await CameraHelper.capture();
    if (!context.mounted) return;

    var status = result.status;
    if (status == CaptureStatus.saved) {
      try {
        await ref
            .read(habitNotifierProvider.notifier)
            .saveMomentImage(habit.id, result.path!, ref.read(todayProvider));
      } catch (_) {
        status = CaptureStatus.failed; // detail sudah dicatat HabitNotifier
      }
    }
    if (!context.mounted) return;

    showAppSnackBar(
      context,
      CameraHelper.messageFor(status, habit.title),
      key: status == CaptureStatus.cancelled
          ? const Key('camera_cancelled_snackbar')
          : null,
      isError: status == CaptureStatus.permissionDenied ||
          status == CaptureStatus.failed,
    );
  }
}

/// Titik kecil di ikon awan: hijau = tersinkron, kuning = menunggu/sedang
/// sinkron, merah = gagal atau perlu dipilih (konflik). Tidak tampil saat
/// sinkron otomatis mati / belum login. Keterangan lengkapnya ada di Cloud
/// Sync dan dibacakan pembaca layar.
class _AutoSyncDot extends StatelessWidget {
  const _AutoSyncDot({required this.status});

  final AutoSyncStatus status;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final (color, label) = switch (status) {
      AutoSyncStatus.synced => (p.success, 'Data sudah tersinkron'),
      AutoSyncStatus.pending ||
      AutoSyncStatus.syncing =>
        (p.warning, 'Menunggu sinkron'),
      AutoSyncStatus.error => (p.danger, 'Sinkron gagal'),
      AutoSyncStatus.conflict => (p.danger, 'Sinkron perlu dipilih'),
      AutoSyncStatus.off || AutoSyncStatus.notLoggedIn => (null, null),
    };
    if (color == null) return const SizedBox.shrink();
    return Semantics(
      label: label,
      child: Container(
        key: Key('auto_sync_dot_${status.name}'),
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: p.background, width: 1.5),
        ),
      ),
    );
  }
}
