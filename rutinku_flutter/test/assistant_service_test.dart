import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/services/analytics_service.dart';
import 'package:rutinku_flutter/services/assistant_service.dart';
import 'package:rutinku_flutter/utils/date_id.dart';

/// Kamis, 26 November 2026.
final now = DateTime(2026, 11, 26, 8);

HabitModel habit(
  String id,
  String title, {
  bool Function(int daysAgo, DateTime day)? done,
  int value = 0,
  int target = 1,
  String? unit,
  String? reminder,
  List<int> days = const [],
  String? parent,
}) =>
    HabitModel(
      id: id,
      title: title,
      targetValue: target,
      unit: unit,
      reminderTime: reminder,
      scheduledDays: days,
      parentHabitId: parent,
      records: [
        for (var i = 1; i <= 28; i++)
          if (value > 0)
            HabitRecord(
              date: DateId.key(DateId.shift(now, -i)),
              status: value >= target ? 'completed' : 'pending',
              currentValue: value,
            )
          else if (done?.call(i, DateId.shift(now, -i)) ?? false)
            HabitRecord(date: DateId.key(DateId.shift(now, -i))),
      ],
    );

AssistantService assistant(List<HabitModel> habits) =>
    AssistantService(habits, now: now);

void main() {
  group('Memahami pertanyaan', () {
    test('setiap pertanyaan siap pakai dijawab dengan topiknya', () {
      const expected = {
        AssistantService.askToday: AssistantTopic.today,
        AssistantService.askWeek: AssistantTopic.week,
        AssistantService.askSuggestions: AssistantTopic.suggestions,
        AssistantService.askMissedDays: AssistantTopic.missedDays,
        AssistantService.askAttention: AssistantTopic.attention,
        AssistantService.askConsistent: AssistantTopic.consistent,
        AssistantService.askStreaks: AssistantTopic.streaks,
        AssistantService.askTomorrow: AssistantTopic.tomorrow,
        AssistantService.askHelp: AssistantTopic.help,
      };
      expected.forEach((question, topic) {
        expect(AssistantService.topicOf(question), topic, reason: question);
      });
    });

    test('kalimat bebas dengan imbuhan dan tanda baca', () {
      const samples = {
        'Tolong rangkumkan minggu ini dong!': AssistantTopic.week,
        'kasih saran dong': AssistantTopic.suggestions,
        'gimana cara memperbaiki kebiasaanku?': AssistantTopic.suggestions,
        'data saya dikirim ke internet?': AssistantTopic.privacy,
        'Halo': AssistantTopic.greeting,
        'makasih ya': AssistantTopic.thanks,
        'siapa presiden pertama?': AssistantTopic.unknown,
      };
      samples.forEach((question, topic) {
        expect(AssistantService.topicOf(question), topic, reason: question);
      });
    });

    test('nama rutinitas dikenali dari judul atau satu kata khas', () {
      final service = assistant([
        habit('1', 'Lari Pagi'),
        habit('2', 'Baca Buku'),
        habit('3', 'Baca Buku Harian'),
      ]);
      expect(service.habitIn('gimana lari pagi?')?.id, '1');
      expect(service.habitIn('progres lari')?.id, '1');
      expect(service.habitIn('baca buku harian')?.id, '3');
      // "baca" dimiliki dua rutinitas, "pagi" adalah kata umum.
      expect(service.habitIn('baca'), isNull);
      expect(service.habitIn('selamat pagi'), isNull);
    });
  });

  group('Jawaban jujur', () {
    test('di luar topik: bilang tidak bisa, bukan mengarang', () {
      final reply = assistant([habit('1', 'Lari')]).reply('cuaca hari Sabtu');
      expect(reply.topic, AssistantTopic.unknown);
      expect(reply.text, contains('belum bisa menjawab'));
      expect(reply.followUps, isNotEmpty);
    });

    test('tanpa rutinitas: arahkan membuat dulu', () {
      expect(
        assistant([]).reply(AssistantService.askSuggestions).text,
        contains('Belum ada rutinitas'),
      );
    });

    test('catatan belum cukup: sebutkan kekurangannya, tanpa usulan', () {
      final id = '${DateTime(2026, 11, 23).millisecondsSinceEpoch}';
      final reply = assistant([habit(id, 'Lari')])
          .reply(AssistantService.askSuggestions);
      expect(reply.text, contains('belum cukup'));
      expect(reply.text, contains('baru 3'));
      expect(reply.proposals, isEmpty);
    });

    test('ringkasan minggu sama dengan angka Analitik', () {
      final habits = [
        habit('1', 'Lari', done: (i, _) => i.isEven),
        habit('2', 'Baca', done: (i, _) => true),
      ];
      final tally = AnalyticsService(habits, now: now).weekTally(0);
      final reply = assistant(habits).reply(AssistantService.askWeek);
      expect(reply.text, contains('${tally.done} dari ${tally.scheduled}'));
      expect(reply.text, contains('${tally.percent.round()}%'));
    });
  });

  group('Usulan disertai bukti dari catatan', () {
    AssistantProposal? only(List<HabitModel> habits) => assistant(habits)
        .reply(AssistantService.askSuggestions)
        .proposals
        .firstOrNull;

    test('target yang tak pernah tercapai diturunkan ke nilai tengah', () {
      final air = habit('1', 'Minum Air', target: 8, value: 5, unit: 'gelas');
      final proposal = only([air])!;
      expect(proposal.targetValue, 5);
      expect(proposal.evidence, contains('Target 8 gelas tercapai 0 dari 28'));
      expect(proposal.applyTo(air).targetValue, 5);
    });

    test('hari yang selalu gagal dilepas dari jadwal', () {
      final jurnal = habit('1', 'Jurnal', done: (_, d) => d.weekday != 2);
      final proposal = only([jurnal])!;
      expect(proposal.actionLabel, 'Liburkan setiap Selasa');
      expect(proposal.evidence, contains('Selasa terlewat 4 dari 4 kali'));
      expect(proposal.applyTo(jurnal).scheduledDays, [1, 3, 4, 5, 6, 7]);
    });

    test('sering terlewat tanpa pengingat: usulkan pengingat', () {
      final proposal = only([habit('1', 'Yoga', done: (i, _) => i.isEven)])!;
      expect(proposal.actionLabel, 'Pilih jam pengingat');
      expect(proposal.evidence, contains('14 dari 28'));
    });

    test('sudah diingatkan tapi terlewat: kaitkan ke yang terjaga', () {
      final yoga =
          habit('1', 'Yoga', done: (i, _) => i.isEven, reminder: '06:00');
      final air = habit('2', 'Minum Air', done: (_, _) => true);
      final proposal = only([yoga, air])!;
      expect(proposal.parentHabitId, '2');
      expect(proposal.applyTo(yoga).parentHabitId, '2');
    });

    test('pemicu harus berdekatan jamnya', () {
      final tidur =
          habit('1', 'Tidur Awal', done: (i, _) => i.isEven, reminder: '22:15');
      bool always(int _, DateTime _) => true;
      final pagi = habit('2', 'Minum Air', done: always, reminder: '09:00');
      final malam = habit('3', 'Baca Buku', done: always, reminder: '20:30');
      expect(only([tidur, pagi]), isNull);
      expect(only([tidur, pagi, malam])!.parentHabitId, '3');
    });

    test('tidak mengusulkan tautan yang melingkar', () {
      final yoga =
          habit('1', 'Yoga', done: (i, _) => i.isEven, reminder: '06:00');
      final air = habit('2', 'Minum Air', done: (_, _) => true, parent: '1');
      expect(only([yoga, air]), isNull);
    });

    test('semua terjaga: tidak memaksakan perubahan', () {
      final reply = assistant([habit('1', 'Air', done: (_, _) => true)])
          .reply(AssistantService.askSuggestions);
      expect(reply.proposals, isEmpty);
      expect(reply.text, contains('Belum ada yang perlu diubah'));
    });

    test('usulan hanya mengubah bidangnya, bukan menimpa data terbaru', () {
      final jurnal = habit('1', 'Jurnal', done: (_, d) => d.weekday != 2);
      final proposal = only([jurnal])!;
      final renamed = jurnal.copyWith(title: 'Jurnal Malam', unit: 'halaman');
      final result = proposal.applyTo(renamed);
      expect(result.title, 'Jurnal Malam');
      expect(result.unit, 'halaman');
      expect(result.records, hasLength(renamed.records.length));
    });
  });

  test('teks jawaban tanpa em dash dan tanpa emoji', () {
    final habits = [
      habit('1', 'Yoga', done: (i, _) => i.isEven, reminder: '06:00'),
      habit('2', 'Minum Air', target: 8, value: 5, unit: 'gelas'),
      habit('3', 'Jurnal', done: (_, d) => d.weekday != 2),
    ];
    final service = assistant(habits);
    final slop = RegExp(r'[\u2014\u2192\u2728\u{1F300}-\u{1FAFF}]', unicode: true);
    for (final question in [
      ...service.reply(AssistantService.askHelp).followUps,
      'privasi',
      'halo',
      'apa itu x',
    ]) {
      final reply = service.reply(question);
      for (final text in [
        reply.text,
        ?reply.note,
        for (final p in reply.proposals) ...[p.evidence, p.actionLabel],
      ]) {
        expect(text, isNot(matches(slop)), reason: question);
      }
    }
  });
}
