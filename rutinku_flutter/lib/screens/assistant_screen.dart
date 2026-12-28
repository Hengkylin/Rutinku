import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../notifiers/assistant_notifier.dart';
import '../notifiers/habit_notifier.dart';
import '../notifiers/today_notifier.dart';
import '../services/assistant_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/blocks/block_geometry.dart' show reduceMotion;
import '../widgets/edit_habit_bottom_sheet.dart';
import '../widgets/habit_form_parts.dart';
import '../widgets/month_grid.dart' show ShareBar;
import '../widgets/page_parts.dart';

/// Tab "Asisten": tanya jawab tentang catatan rutinitas. Jawabannya dihitung
/// di HP oleh [AssistantService], jadi langsung tampil tanpa menunggu dan
/// tanpa indikator "sedang mengetik" yang dibuat-buat.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _latestKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Dibuka dari Analitik dengan pertanyaan yang sudah terisi, atau kembali
    // ke percakapan sebelumnya.
    if (ref.read(assistantProvider).isNotEmpty) _scrollToLatest();
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _ask(String question) {
    if (question.trim().isEmpty) {
      _inputFocus.requestFocus();
      return;
    }
    ref.read(assistantProvider.notifier).ask(question);
    _input.clear();
    _scrollToLatest();
  }

  /// Pertanyaan terbaru ditaruh di puncak layar agar jawabannya terbaca dari
  /// awal, bukan dari ujung bawahnya.
  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _latestKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: reduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// Membuka form Edit berisi usulan. Usulan diterapkan ke data terbaru,
  /// karena rutinitasnya bisa sudah berubah sejak jawaban ini dibuat.
  void _openProposal(AssistantProposal proposal) {
    final habit = ref
        .read(habitNotifierProvider)
        .value
        ?.where((h) => h.id == proposal.habitId)
        .firstOrNull;
    if (habit == null) {
      showAppSnackBar(
        context,
        '"${proposal.habitTitle}" sudah dihapus',
        isError: true,
      );
      return;
    }
    EditHabitBottomSheet.show(
      context,
      proposal.applyTo(habit),
      note: 'Usulan: ${proposal.actionLabel}. Periksa lalu simpan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(assistantProvider);
    final habitState = ref.watch(habitNotifierProvider);
    final habits = habitState.value ?? const <HabitModel>[];
    final today = ref.watch(todayProvider);
    final opening = AssistantService(habits, now: today).opening();


    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    key: const Key('assistant_conversation'),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ScreenTitle(
                          'Asisten',
                          subtitle: 'Menjawab dari catatan di HP ini, tanpa '
                              'internet',
                          trailing: entries.isEmpty
                              ? null
                              : IconButton(
                                  key: const Key('assistant_clear'),
                                  tooltip: 'Hapus percakapan',
                                  icon: const Icon(Icons.delete_sweep_outlined),
                                  onPressed: ref
                                      .read(assistantProvider.notifier)
                                      .clear,
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: habitState.isLoading && habits.isEmpty
                              ? const Center(
                                  child: CircularProgressIndicator(
                                    semanticsLabel: 'Memuat catatan rutinitas',
                                  ),
                                )
                              : habitState.hasError && habits.isEmpty
                                  ? StateMessage.error(
                                      message: errorText(habitState.error!),
                                      onRetry: () => ref
                                          .read(habitNotifierProvider.notifier)
                                          .retryFetch(),
                                    )
                                  : _ReplyView(
                                      reply: opening,
                                      onProposal: _openProposal,
                                    ),
                        ),
                        if (entries.isEmpty && !habitState.isLoading)
                          _Starters(questions: opening.followUps, onAsk: _ask),
                        for (final entry in entries)
                          _EntryView(
                            key: ValueKey(entry.id),
                            anchorKey:
                                entry == entries.last ? _latestKey : null,
                            entry: entry,
                            onProposal: _openProposal,
                          ),
                      ],
                    ),
                  ),
                ),
                _buildComposer(
                  entries.isEmpty ? const [] : entries.last.reply.followUps,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(List<String> followUps) {
    final p = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.outline)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (followUps.isNotEmpty) ...[
              SingleChildScrollView(
                key: const Key('assistant_follow_ups'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final question in followUps)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ActionChip(
                          label: Text(question),
                          onPressed: () => _ask(question),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ] else
              const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      label: 'Pertanyaan untuk asisten',
                      child: TextField(
                        key: const Key('assistant_input'),
                        controller: _input,
                        focusNode: _inputFocus,
                        maxLength: 200,
                        textInputAction: TextInputAction.send,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: _ask,
                        decoration: habitInputDecoration(
                          hintText: 'Tanya tentang rutinitasmu',
                        ).copyWith(counterText: ''),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    key: const Key('assistant_send'),
                    tooltip: 'Kirim pertanyaan',
                    // Tema IconButton memakai warna tinta; di atas bidang
                    // berwarna ikonnya harus memakai pasangan kontrasnya.
                    style: IconButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.onPrimary,
                    ),
                    icon: const Icon(Icons.arrow_upward_rounded),
                    onPressed: () => _ask(_input.text),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pertanyaan pembuka. Daftar penuh, bukan deretan chip yang terpotong,
/// supaya langsung terlihat apa saja yang bisa ditanyakan.
class _Starters extends StatelessWidget {
  const _Starters({required this.questions, required this.onAsk});

  final List<String> questions;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('assistant_starters'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Mau tanya apa?'),
          const SizedBox(height: 10),
          AppPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final question in questions) ...[
                  if (question != questions.first)
                    const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    title: Text(question),
                    onTap: () => onAsk(question),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pertanyaan pengguna di kanan, jawabannya di bawahnya selebar layar.
/// Muncul sekali dengan gerakan pendek agar terlihat mana yang baru.
class _EntryView extends StatelessWidget {
  const _EntryView({
    super.key,
    required this.anchorKey,
    required this.entry,
    required this.onProposal,
  });

  final Key? anchorKey;
  final AssistantEntry entry;
  final ValueChanged<AssistantProposal> onProposal;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - value)),
          child: child,
        ),
      ),
      child: Padding(
        key: anchorKey,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                margin: const EdgeInsets.only(left: 48),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppRadius.card),
                    topRight: Radius.circular(AppRadius.card),
                    bottomLeft: Radius.circular(AppRadius.card),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: Text(
                  entry.question,
                  style: text.bodyMedium?.copyWith(color: p.onPrimary),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: _ReplyView(reply: entry.reply, onProposal: onProposal),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReplyView extends StatelessWidget {
  const _ReplyView({required this.reply, required this.onProposal});

  final AssistantReply reply;
  final ValueChanged<AssistantProposal> onProposal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(reply.text, style: text.bodyLarge),
        if (reply.rows.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final row in reply.rows) _RowView(row: row),
        ],
        for (final proposal in reply.proposals) ...[
          const SizedBox(height: 12),
          AppPanel(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(proposal.habitTitle, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(proposal.evidence, style: text.bodyMedium),
                const SizedBox(height: 10),
                OutlinedButton(
                  key: Key('assistant_proposal_${proposal.habitId}'),
                  onPressed: () => onProposal(proposal),
                  child: Text(
                    proposal.actionLabel,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (reply.note != null) ...[
          const SizedBox(height: 10),
          Text(reply.note!, style: text.bodySmall),
        ],
      ],
    );
  }
}

class _RowView extends StatelessWidget {
  const _RowView({required this.row});

  final AssistantRow row;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: MergeSemantics(
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Text(row.label, style: text.titleSmall),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 2,
                  child: Text(
                    row.value,
                    textAlign: TextAlign.end,
                    style: text.bodyMedium,
                  ),
                ),
              ],
            ),
            if (row.fraction != null) ...[
              const SizedBox(height: 6),
              ShareBar(fraction: row.fraction!),
            ],
          ],
        ),
      ),
    );
  }
}
