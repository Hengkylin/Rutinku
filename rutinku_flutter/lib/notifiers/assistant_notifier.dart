import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/habit_model.dart';
import '../services/assistant_service.dart';
import 'habit_notifier.dart';
import 'today_notifier.dart';

/// Satu pertanyaan beserta jawabannya.
class AssistantEntry {
  const AssistantEntry({
    required this.id,
    required this.question,
    required this.reply,
  });

  final int id;
  final String question;
  final AssistantReply reply;
}

/// Percakapan dengan asisten. Hanya di memori: `MainScreen` menjaganya tetap
/// hidup saat berpindah tab, dan ikut hilang saat logout, sehingga akun lain
/// di HP yang sama tidak bisa membacanya.
class AssistantNotifier extends Notifier<List<AssistantEntry>> {
  /// Pertanyaan lama dibuang agar daftar tidak tumbuh tanpa batas.
  static const int maxEntries = 40;

  int _nextId = 0;

  @override
  List<AssistantEntry> build() => const [];

  void ask(String question) {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;
    final service = AssistantService(
      ref.read(habitNotifierProvider).value ?? const <HabitModel>[],
      now: ref.read(todayProvider),
    );
    final entries = [
      ...state,
      AssistantEntry(
        id: _nextId++,
        question: trimmed,
        reply: service.reply(trimmed),
      ),
    ];
    state = entries.length > maxEntries
        ? entries.sublist(entries.length - maxEntries)
        : entries;
  }

  void clear() => state = const [];
}

final assistantProvider =
    NotifierProvider.autoDispose<AssistantNotifier, List<AssistantEntry>>(
  AssistantNotifier.new,
);
