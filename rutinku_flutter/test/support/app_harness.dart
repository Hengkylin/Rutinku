import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/notifiers/today_notifier.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:rutinku_flutter/services/notification_service.dart';
import 'package:rutinku_flutter/theme/app_theme.dart';
import 'package:rutinku_flutter/utils/date_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pengingat yang "berhasil" tanpa menyentuh plugin perangkat.
class FakeNotificationService extends Fake implements NotificationService {
  @override
  Future<String?> refreshTimeZone() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// Kamis, 26 November 2026.
final testNow = DateTime(2026, 11, 26, 8);

/// Rutinitas dengan check-in pada `testNow - i hari` untuk setiap [doneAgo].
HabitModel testHabit(
  String id,
  String title, {
  Iterable<int> doneAgo = const [],
  int target = 1,
  String? unit,
  List<int> days = const [],
}) =>
    HabitModel(
      id: id,
      title: title,
      targetValue: target,
      unit: unit,
      scheduledDays: days,
      records: [
        for (final i in doneAgo)
          HabitRecord(
            date: DateId.key(DateId.shift(testNow, -i)),
            currentValue: target > 1 ? target : 0,
          ),
      ],
    );

/// Isi penyimpanan lokal dengan [habits] seperti yang ditulis repository.
void seedHabits(List<HabitModel> habits) => SharedPreferences.setMockInitialValues({
      HabitRepository.storageKey:
          '[${habits.map((h) => h.toJson()).join(',')}]',
    });

Future<List<HabitModel>> storedHabits() =>
    HabitRepository(notificationService: FakeNotificationService())
        .fetchHabits();

/// [child] di dalam tema aplikasi, dengan jam tetap dan repository asli di
/// atas SharedPreferences tiruan (tanpa notifikasi sungguhan).
Widget harness(
  Widget child, {
  bool reduceMotion = false,
  List<Override> overrides = const [],
}) =>
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => testNow),
        habitRepositoryProvider.overrideWith(
          (ref) => HabitRepository(
            notificationService: FakeNotificationService(),
            clock: () => testNow,
          ),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        locale: const Locale('id'),
        supportedLocales: const [Locale('id')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, page) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: page!,
        ),
        home: child,
      ),
    );
