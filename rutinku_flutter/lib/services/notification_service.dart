import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'app_logger.dart';

class NotificationService {
  static final _log = AppLogger.get('notifikasi');

  NotificationService._internal();
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  /// Konfigurasi zona waktu lokal agar sesuai dengan jam perangkat
  void _configureLocalTimeZone() {
    tz.initializeTimeZones();
    try {
      final offsetHours = DateTime.now().timeZoneOffset.inHours;
      String locationName = 'Asia/Jakarta'; // Default zona waktu Indonesia (WIB)

      if (offsetHours == 8) {
        locationName = 'Asia/Makassar'; // WITA
      } else if (offsetHours == 9) {
        locationName = 'Asia/Jayapura'; // WIT
      } else {
        // Coba cocokkan dengan lokasi lain di timezone database
        final systemTz = DateTime.now().timeZoneName;
        if (tz.timeZoneDatabase.locations.containsKey(systemTz)) {
          locationName = systemTz;
        } else {
          final matchingLocation = tz.timeZoneDatabase.locations.values.firstWhere(
            (loc) => loc.currentTimeZone.offset == DateTime.now().timeZoneOffset,
            orElse: () => tz.getLocation('Asia/Jakarta'),
          );
          locationName = matchingLocation.name;
        }
      }
      tz.setLocalLocation(tz.getLocation(locationName));
    } catch (e) {
      // Fallback aman jika terjadi anomali sistem
      _log.warning('Zona waktu tidak terdeteksi, memakai Asia/Jakarta', e);
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    }
  }

  /// Inisialisasi plugin notifikasi dan timezone
  Future<void> init() async {
    if (_isInitialized) return;

    _configureLocalTimeZone();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@drawable/ic_notification');

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    try {
      await _notificationsPlugin.initialize(settings: initSettings);
      _isInitialized = true;
    } catch (e, s) {
      // Menangani environment tanpa native channel (misal saat flutter test)
      _log.warning('Inisialisasi notifikasi gagal', e, s);
    }
  }

  /// Meminta izin notifikasi (khusus Android 13+ dan iOS).
  ///
  /// Setiap permintaan izin dibungkus try-catch terpisah sehingga penolakan
  /// atau error pada satu izin tidak menghambat izin lain maupun alur utama
  /// aplikasi (tidak pernah melempar exception ke pemanggil).
  /// Mengembalikan status izin notifikasi setelah diminta: `true` aktif,
  /// `false` ditolak, `null` tidak diketahui (mis. bukan Android / tes).
  Future<bool?> requestPermission() async {
    // 1. Izin notifikasi Android 13+ (POST_NOTIFICATIONS)
    try {
      final androidImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidImplementation?.requestNotificationsPermission();
    } catch (e) {
      // Izin ditolak / environment non-mobile (test): lanjutkan tanpa crash
      _log.warning('Permintaan izin notifikasi gagal', e);
    }

    // 2. Izin alarm presisi Android 12+/14+ (SCHEDULE_EXACT_ALARM)
    try {
      final androidImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidImplementation?.requestExactAlarmsPermission();
    } catch (e) {
      // Izin ditolak / tidak didukung: lanjutkan tanpa crash
      _log.warning('Permintaan izin alarm presisi gagal', e);
    }

    // 3. Izin notifikasi iOS
    try {
      final iosImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      await iosImplementation?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      // Mengabaikan error pada environment non-iOS/test
      _log.fine('Izin notifikasi iOS dilewati', e);
    }

    // 4. Status akhir, agar UI bisa memberi tahu pengguna jika pengingat tidak
    //    akan muncul.
    final enabled = await permissionStatus();
    _log.info('Izin notifikasi: ${switch (enabled) {
      true => 'aktif',
      false => 'ditolak',
      null => 'tidak diketahui',
    }}');
    return enabled;
  }

  /// Status izin notifikasi tanpa menampilkan permintaan apa pun: `true`
  /// aktif, `false` belum, `null` tidak diketahui (mis. bukan Android / tes).
  Future<bool?> permissionStatus() async {
    try {
      return await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.areNotificationsEnabled();
    } catch (e) {
      _log.fine('Status izin notifikasi tidak dapat dibaca', e);
      return null;
    }
  }

  /// Menjadwalkan pengingat harian pada jam dan menit tertentu
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    bool skipToday = false,
  }) async {
    try {
      if (!_isInitialized) {
        await init();
      }

      final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
      tz.TZDateTime scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );

      // Mulai besok jika waktu hari ini sudah terlewat, atau jika rutinitas
      // hari ini sudah selesai (issue #7). Notifikasi tetap berulang harian
      // mulai dari tanggal pertama ini.
      if (scheduledDate.isBefore(now) || skipToday) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        'habit_daily_reminders',
        'Pengingat RutinKu',
        channelDescription: 'Notifikasi pengingat harian untuk rutinitas RutinKu',
        importance: Importance.max,
        priority: Priority.high,
      );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notificationsPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      _log.info('Pengingat #$id dijadwalkan harian pukul $hour:$minute '
          '(berikutnya: $scheduledDate${skipToday ? ', hari ini tidak perlu lagi' : ''})');
    } catch (e, s) {
      // Mengabaikan pemanggilan native pada platform yang tidak mendukung (cth. widget test)
      _log.severe('Gagal menjadwalkan pengingat #$id ($hour:$minute)', e, s);
    }
  }

  /// Menjadwalkan pengingat MINGGUAN pada [weekday] (1 = Senin ... 7 = Minggu)
  /// pukul [hour]:[minute], untuk rutinitas yang hanya dijadwalkan pada
  /// hari tertentu. Jika [weekday] adalah hari ini dan jamnya sudah lewat
  /// atau [skipToday] (sudah selesai), kemunculan pertama minggu depan.
  Future<void> scheduleWeeklyReminder({
    required int id,
    required String title,
    required String body,
    required int weekday,
    required int hour,
    required int minute,
    bool skipToday = false,
  }) async {
    try {
      if (!_isInitialized) {
        await init();
      }

      final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
      final daysAhead = (weekday - now.weekday + 7) % 7;
      tz.TZDateTime scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + daysAhead,
        hour,
        minute,
      );
      if (daysAhead == 0 && (scheduledDate.isBefore(now) || skipToday)) {
        scheduledDate = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day + 7,
          hour,
          minute,
        );
      }

      const NotificationDetails notificationDetails = NotificationDetails(
        android: AndroidNotificationDetails(
          'habit_daily_reminders',
          'Pengingat RutinKu',
          channelDescription:
              'Notifikasi pengingat harian untuk rutinitas RutinKu',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await _notificationsPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
      _log.info('Pengingat #$id dijadwalkan mingguan (hari $weekday) pukul '
          '$hour:$minute (berikutnya: $scheduledDate)');
    } catch (e, s) {
      _log.severe(
          'Gagal menjadwalkan pengingat mingguan #$id (hari $weekday)', e, s);
    }
  }

  /// Membatalkan jadwal notifikasi berdasarkan ID
  Future<void> cancelReminder(int id) async {
    try {
      await _notificationsPlugin.cancel(id: id);
    } catch (e) {
      // Mengabaikan pemanggilan native pada environment test
      _log.warning('Gagal membatalkan pengingat', e);
    }
  }

  /// Membatalkan semua notifikasi
  Future<void> cancelAllReminders() async {
    try {
      await _notificationsPlugin.cancelAll();
    } catch (e) {
      // Mengabaikan pemanggilan native pada environment test
      _log.warning('Gagal membatalkan pengingat', e);
    }
  }
}
