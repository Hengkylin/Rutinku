import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rutinku_flutter/models/app_version.dart';
import 'package:rutinku_flutter/models/habit_model.dart';
import 'package:rutinku_flutter/notifiers/auto_sync_notifier.dart';
import 'package:rutinku_flutter/notifiers/habit_notifier.dart';
import 'package:rutinku_flutter/notifiers/today_notifier.dart';
import 'package:rutinku_flutter/notifiers/update_notifier.dart';
import 'package:rutinku_flutter/repositories/habit_repository.dart';
import 'package:rutinku_flutter/screens/login_screen.dart';
import 'package:rutinku_flutter/screens/main_screen.dart';
import 'package:rutinku_flutter/services/auth_service.dart';
import 'package:rutinku_flutter/services/notification_service.dart';
import 'package:rutinku_flutter/services/session_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'support/app_harness.dart';
import 'support/update_fakes.dart';

/// Daftar alarm di HP. Seperti di Android, isinya tetap ada setelah aplikasi
/// diperbarui dan menyimpan zona waktu saat alarm dibuat.
class _AlarmPhone extends Fake implements NotificationService {
  final Map<int, String> alarms = {};
  String? zone = 'Asia/Jakarta';
  int cancelAllCalls = 0;

  @override
  Future<String?> refreshTimeZone() async => zone;

  @override
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    bool skipToday = false,
  }) async =>
      alarms[id] = _describe('harian', hour, minute, skipToday);

  @override
  Future<void> scheduleWeeklyReminder({
    required int id,
    required String title,
    required String body,
    required int weekday,
    required int hour,
    required int minute,
    bool skipToday = false,
  }) async =>
      alarms[id] = _describe('hari $weekday', hour, minute, skipToday);

  String _describe(String repeat, int hour, int minute, bool skipToday) =>
      '$repeat $hour:${'$minute'.padLeft(2, '0')} $zone'
      '${skipToday ? ' mulai besok' : ''}';

  @override
  Future<void> cancelReminder(int id) async => alarms.remove(id);

  @override
  Future<void> cancelAllReminders() async {
    cancelAllCalls++;
    alarms.clear();
  }
}

class _MockAuthService extends Mock implements AuthService {}

/// Pengingat setelah aplikasi diperbarui atau HP pindah zona waktu.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const waterId = '1798561840207';
  const runId = '1796451376537000';
  const deletedId = '1767225600000';
  const newVersion = '1.5.2+20';

  late _AlarmPhone phone;
  late HabitRepository repository;

  /// ID alarm harian di v1.5.1 dan sebelumnya.
  int oldDailyId(String habitId) => habitId.hashCode & 0x7FFFFFFF;

  int newDailyId(String habitId) =>
      HabitRepository.dailyNotificationId(HabitRepository.notificationBaseId(habitId));

  /// HP yang baru diperbarui dari v1.5.1: dua rutinitas dengan alarm ber-ID
  /// lama, dan satu alarm milik rutinitas yang sudah dihapus.
  void seedOldPhone() {
    seedHabits([
      HabitModel(id: waterId, title: 'Minum Air', reminderTime: '08:00'),
      HabitModel(
        id: runId,
        title: 'Lari',
        reminderTime: '06:30',
        scheduledDays: const [1, 5],
      ),
      HabitModel(id: '3', title: 'Tanpa Pengingat'),
    ]);
    phone.alarms
      ..clear()
      ..addAll({
        oldDailyId(waterId): 'lama',
        for (final day in [1, 5])
          (oldDailyId(runId) % 200000000) * 10 + day: 'lama',
        oldDailyId(deletedId): 'lama',
      });
  }

  setUp(() {
    phone = _AlarmPhone();
    repository = HabitRepository(
      notificationService: phone,
      clock: () => testNow,
    );
    seedOldPhone();
  });

  group('Setelah aplikasi diperbarui', () {
    test('alarm lama diganti, tidak ada yang ganda atau tertinggal', () async {
      expect(await repository.refreshReminders(newVersion), isTrue);

      final runBase = HabitRepository.notificationBaseId(runId);
      expect(phone.alarms, {
        newDailyId(waterId): 'harian 8:00 Asia/Jakarta',
        HabitRepository.weeklyNotificationId(runBase, 1):
            'hari 1 6:30 Asia/Jakarta',
        HabitRepository.weeklyNotificationId(runBase, 5):
            'hari 5 6:30 Asia/Jakarta',
      });
    });

    test('mencentang, mengubah jam, lalu menghapus: selalu satu alarm',
        () async {
      seedHabits([
        HabitModel(id: waterId, title: 'Minum Air', reminderTime: '08:00'),
      ]);
      await repository.refreshReminders(newVersion);

      await repository.toggleCheckIn(waterId, testNow);
      expect(phone.alarms.values, ['harian 8:00 Asia/Jakarta mulai besok']);

      await repository.updateHabit(waterId, 'Minum Air', '', '09:30');
      expect(phone.alarms.values, ['harian 9:30 Asia/Jakarta mulai besok']);

      await repository.deleteHabit(waterId);
      expect(phone.alarms, isEmpty);
    });

    test('rutinitas yang sudah selesai hari ini tidak diingatkan lagi',
        () async {
      seedHabits([
        testHabit(waterId, 'Minum Air', doneAgo: [0])
            .copyWith(reminderTime: '20:00'),
      ]);

      await repository.refreshReminders(newVersion);

      expect(phone.alarms.values, ['harian 20:00 Asia/Jakarta mulai besok']);
    });

    test('versi dan zona sama: alarm tidak disentuh lagi', () async {
      await repository.refreshReminders(newVersion);
      final before = Map.of(phone.alarms);

      expect(await repository.refreshReminders(newVersion), isFalse);

      expect(phone.cancelAllCalls, 1);
      expect(phone.alarms, before);
    });

    test('versi berikutnya menyusun ulang lagi', () async {
      await repository.refreshReminders(newVersion);
      expect(await repository.refreshReminders('1.5.3+21'), isTrue);
      expect(phone.cancelAllCalls, 2);
    });
  });

  test('pindah dari WIB ke WITA: alarm memakai zona baru', () async {
    await repository.refreshReminders(newVersion);

    phone.zone = 'Asia/Makassar';
    expect(await repository.refreshReminders(newVersion), isTrue);

    expect(phone.alarms, hasLength(3));
    expect(phone.alarms.values, everyElement(contains('Asia/Makassar')));
  });

  group('Saat gagal, alarm yang ada tetap berbunyi dan dicoba lagi', () {
    test('plugin notifikasi belum siap', () async {
      final before = Map.of(phone.alarms);
      phone.zone = null;

      expect(await repository.refreshReminders(newVersion), isFalse);
      expect(phone.alarms, before);

      phone.zone = 'Asia/Jakarta';
      expect(await repository.refreshReminders(newVersion), isTrue);
    });

    test('data rutinitas tidak terbaca', () async {
      final before = Map.of(phone.alarms);
      final prefs = await SharedPreferences.getInstance();
      final habits = prefs.getString(HabitRepository.storageKey)!;
      await prefs.setString(HabitRepository.storageKey, '{rusak');

      await expectLater(
        repository.refreshReminders(newVersion),
        throwsFormatException,
      );
      expect(phone.alarms, before);

      await prefs.setString(HabitRepository.storageKey, habits);
      expect(await repository.refreshReminders(newVersion), isTrue);
    });
  });

  group('reminderRefreshProvider', () {
    ProviderContainer container(FakeAppUpdater updater) {
      final container = ProviderContainer(overrides: [
        appUpdaterProvider.overrideWithValue(updater),
        habitRepositoryProvider.overrideWithValue(repository),
      ]);
      addTearDown(container.dispose);
      return container;
    }

    test('memakai versi aplikasi yang terpasang', () async {
      final updater = FakeAppUpdater(installed: '1.5.2+20');
      final refresh = container(updater).read(reminderRefreshProvider);

      await refresh();
      await refresh();
      expect(phone.cancelAllCalls, 1);

      updater.installed = '1.5.2+21';
      await refresh();
      expect(phone.cancelAllCalls, 2);
    });

    test('versi tidak terbaca: tidak melempar error, alarm utuh', () async {
      final before = Map.of(phone.alarms);
      await container(_BrokenUpdater()).read(reminderRefreshProvider)();
      expect(phone.alarms, before);
    });
  });

  group('ID notifikasi', () {
    test('nilainya tetap di semua versi Dart', () {
      // Dihitung terpisah dengan FNV-1a 32-bit. Jika test ini gagal, alarm di
      // HP pengguna memakai ID yang tidak dikenal lagi.
      expect(HabitRepository.notificationBaseId(waterId), 267551529);
      expect(HabitRepository.notificationBaseId(deletedId), 145518115);
    });

    test('harian dan 7 mingguan berbeda, 32-bit positif', () {
      for (final base in [0, 1, 145518115, 0x0FFFFFFF]) {
        final ids = {
          HabitRepository.dailyNotificationId(base),
          for (var day = 1; day <= 7; day++)
            HabitRepository.weeklyNotificationId(base, day),
        };
        expect(ids, hasLength(8));
        expect(ids.every((id) => id >= 0 && id <= 0x7FFFFFFF), isTrue);
      }
    });
  });

  group('Zona waktu alarm', () {
    final december = DateTime.utc(2026, 12, 29);
    final july = DateTime.utc(2027, 7, 1);

    setUpAll(tz.initializeTimeZones);

    /// Zona yang dipilih untuk HP yang berada di [place] pada [now].
    String zoneAt(String place, DateTime now) {
      final here = tz.getLocation(place).timeZone(now.millisecondsSinceEpoch);
      return NotificationService.alarmZoneFor(
          here.offset, here.abbreviation, now);
    }

    test('WIB, WITA, dan WIT memakai zona Indonesia, bukan yang jamnya sama',
        () {
      for (final now in [december, july]) {
        for (final place in ['Asia/Jakarta', 'Asia/Makassar', 'Asia/Jayapura']) {
          expect(zoneAt(place, now), place);
        }
        expect(zoneAt('Asia/Pontianak', now), 'Asia/Jakarta');
        expect(zoneAt('Asia/Singapore', now), 'Asia/Makassar');
      }
    });

    test('jam pecahan tidak dibulatkan ke WITA atau WIT', () {
      for (final now in [december, july]) {
        for (final (place, offset) in [
          ('Australia/Darwin', const Duration(hours: 9, minutes: 30)),
          ('Australia/Eucla', const Duration(hours: 8, minutes: 45)),
          ('Asia/Kolkata', const Duration(hours: 5, minutes: 30)),
        ]) {
          final zone = tz.getLocation(zoneAt(place, now));
          expect(zone.timeZone(now.millisecondsSinceEpoch).offset, offset,
              reason: '$place $now');
        }
      }
    });

    test('selisih yang tidak dikenal: WIB', () {
      expect(
        NotificationService.alarmZoneFor(
            const Duration(hours: 7, minutes: 7), '?', december),
        'Asia/Jakarta',
      );
    });

    test('refreshTimeZone: null sebelum plugin siap, lalu zona HP dipakai '
        'untuk alarm', () async {
      final service = NotificationService();
      expect(await service.refreshTimeZone(), isNull);

      const channel = MethodChannel('dexterous.com/flutter/local_notifications');
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      AndroidFlutterLocalNotificationsPlugin.registerWith();

      final now = DateTime.now();
      final zone = NotificationService.alarmZoneFor(
          now.timeZoneOffset, now.timeZoneName, now);
      // HP pindah zona sejak plugin disiapkan.
      await service.refreshTimeZone();
      tz.setLocalLocation(tz.getLocation('Pacific/Kiritimati'));
      expect(await service.refreshTimeZone(), zone);

      await service.scheduleDailyReminder(
          id: 8, title: 'a', body: 'b', hour: 7, minute: 0);
      final scheduled = calls.singleWhere((c) => c.method == 'zonedSchedule');
      expect((scheduled.arguments as Map)['timeZoneName'], zone);
    });
  });

  group('MainScreen', () {
    late _MockAuthService auth;
    late List<String> events;
    late DateTime now;
    final loginAt = DateTime(2026, 12, 10, 8);

    setUp(() {
      now = DateTime(2026, 12, 12, 9);
      events = [];
      auth = _MockAuthService();
      when(() => auth.currentUser).thenReturn(const User(
        id: 'user-1',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-12-01T00:00:00Z',
      ));
      when(() => auth.logout()).thenAnswer((_) async => events.add('logout'));
      SharedPreferences.setMockInitialValues({
        SessionPolicy.startedAtKey: loginAt.toIso8601String(),
      });
    });

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          reminderRefreshProvider
              .overrideWithValue(() async => events.add('susun')),
          autoSyncCancelRemindersProvider
              .overrideWithValue(() async => events.add('batalkan')),
        ],
        child: MaterialApp(home: MainScreen(authService: auth)),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }

    testWidgets('dicek saat aplikasi dibuka dan setiap kembali ke depan',
        (tester) async {
      await pump(tester);
      expect(events, ['susun']);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(events, ['susun', 'susun']);
    });

    testWidgets('sesi habis: logout, pengingat tidak dijadwalkan lagi',
        (tester) async {
      now = DateTime(2026, 12, 17, 9);
      await pump(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(events, ['batalkan', 'logout']);
    });
  });
}

class _BrokenUpdater extends FakeAppUpdater {
  @override
  Future<AppVersion> installedVersion() async =>
      throw const FormatException('Versi aplikasi tidak dikenal');
}
