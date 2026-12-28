import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/app_version.dart';
import 'package:rutinku_flutter/models/update_problem.dart';
import 'package:rutinku_flutter/notifiers/today_notifier.dart';
import 'package:rutinku_flutter/notifiers/update_notifier.dart';
import 'package:rutinku_flutter/services/app_updater.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/update_fakes.dart';

void main() {
  late FakeUpdateRepository repository;
  late FakeAppUpdater updater;
  late DateTime now;
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = FakeUpdateRepository(latest: testRelease('1.4.0'));
    updater = FakeAppUpdater();
    now = DateTime(2026, 12, 29, 9);
    container = ProviderContainer(overrides: [
      updateRepositoryProvider.overrideWithValue(repository),
      appUpdaterProvider.overrideWithValue(updater),
      clockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);
  });

  UpdateState state() => container.read(updateProvider);
  UpdateNotifier notifier() => container.read(updateProvider.notifier);

  /// Memberi giliran pekerjaan yang tidak ditunggu (dialog pemasangan).
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('cek otomatis', () {
    test('versi baru: pengguna diberi tahu', () async {
      expect(await notifier().checkAutomatically(), isTrue);
      expect(state().phase, UpdatePhase.available);
      expect(state().release!.version.name, '1.4.0');
      expect(state().installed!.toString(), '1.3.1+16');
    });

    test('sudah terbaru: diam, dan APK lama dibersihkan', () async {
      updater.installed = '1.4.0+17';
      expect(await notifier().checkAutomatically(), isFalse);
      expect(state().phase, UpdatePhase.upToDate);
      expect(state().release, isNull);
      expect(repository.cleanUps, 1);
    });

    test('belum ada rilis: diam', () async {
      repository.latest = null;
      expect(await notifier().checkAutomatically(), isFalse);
      expect(state().phase, UpdatePhase.upToDate);
    });

    test('offline: diam, tanpa pesan gagal, dicoba lagi berikutnya', () async {
      repository.fetchProblem = UpdateProblem.offline;
      expect(await notifier().checkAutomatically(), isFalse);
      expect(state().problem, isNull);

      repository.fetchProblem = null;
      expect(await notifier().checkAutomatically(), isTrue);
    });

    test('paling sering setiap 12 jam, di antaranya memakai hasil terakhir',
        () async {
      await notifier().checkAutomatically();
      now = now.add(const Duration(hours: 11));
      expect(await notifier().checkAutomatically(), isTrue);
      expect(repository.fetches, 1);

      now = now.add(const Duration(hours: 1));
      await notifier().checkAutomatically();
      expect(repository.fetches, 2);
    });

    test('jam HP dimundurkan: pengecekan tetap berjalan', () async {
      await notifier().checkAutomatically();
      now = now.subtract(const Duration(days: 30));
      await notifier().checkAutomatically();
      expect(repository.fetches, 2);
    });

    test('hasil terakhir hilang sendiri setelah versi itu terpasang', () async {
      await notifier().checkAutomatically();
      updater.installed = '1.4.0+17'; // aplikasi dibuka lagi setelah update
      expect(await notifier().checkAutomatically(), isFalse);
      expect(repository.fetches, 1);
      expect(state().release, isNull);
    });

    test('tidak mengganggu unduhan yang sedang berjalan', () async {
      await notifier().check();
      repository.downloadGate = Completer<void>();
      final update = notifier().startUpdate();
      await settle();

      expect(await notifier().checkAutomatically(), isFalse);
      expect(state().phase, UpdatePhase.downloading);
      repository.downloadGate!.complete();
      await update;
    });

    test('selain Android: tidak melakukan apa-apa', () async {
      final desktop = ProviderContainer(overrides: [
        updateRepositoryProvider.overrideWithValue(repository),
        appUpdaterProvider.overrideWithValue(AppUpdater()),
      ]);
      addTearDown(desktop.dispose);
      final other = desktop.read(updateProvider.notifier);

      expect(await other.checkAutomatically(), isFalse);
      await other.check();
      expect(desktop.read(updateProvider).problem, UpdateProblem.unsupported);
      expect(repository.fetches, 0);
    });
  });

  group('menunda', () {
    test('tidak diberi tahu lagi selama 3 hari, tetapi tetap terlihat',
        () async {
      await notifier().checkAutomatically();
      await notifier().sheetClosed();

      now = now.add(const Duration(days: 2));
      expect(await notifier().checkAutomatically(), isFalse);
      expect(state().phase, UpdatePhase.available);

      now = now.add(const Duration(days: 1));
      expect(await notifier().checkAutomatically(), isTrue);
    });

    test('versi yang lebih baru lagi langsung diberitahukan', () async {
      await notifier().checkAutomatically();
      await notifier().sheetClosed();

      repository.latest = testRelease('1.4.1');
      now = now.add(const Duration(days: 1));
      expect(await notifier().checkAutomatically(), isTrue);
      expect(state().release!.version.name, '1.4.1');
    });

    test('menutup lembar saat mengunduh tidak menghentikan unduhan', () async {
      await notifier().check();
      repository.downloadGate = Completer<void>();
      final update = notifier().startUpdate();
      await settle();

      await notifier().sheetClosed();
      expect(state().phase, UpdatePhase.downloading);
      repository.downloadGate!.complete();
      await update;
      expect(state().phase, UpdatePhase.installing);
    });
  });

  group('cek manual', () {
    test('selalu bertanya ke server', () async {
      await notifier().check();
      await notifier().check();
      expect(repository.fetches, 2);
      expect(state().phase, UpdatePhase.available);
    });

    test('offline: pesan jelas, lalu bisa dicoba lagi', () async {
      repository.fetchProblem = UpdateProblem.offline;
      await notifier().check();
      expect(state().phase, UpdatePhase.failed);
      expect(state().problem, UpdateProblem.offline);

      repository.fetchProblem = null;
      await notifier().retry();
      expect(state().phase, UpdatePhase.available);
    });
  });

  group('unduh dan pasang', () {
    setUp(() => notifier().check());

    test('berhasil: unduh, periksa, lalu dialog pemasangan Android', () async {
      await notifier().startUpdate();
      expect(state().phase, UpdatePhase.installing);
      expect(updater.installedPaths, ['rutinku-1.4.0.apk']);

      updater.dialogs.single.complete(InstallResult.success);
      await settle();
      expect(state().phase, UpdatePhase.upToDate);
    });

    test('progres mengikuti byte yang masuk', () async {
      repository.downloadGate = Completer<void>();
      final update = notifier().startUpdate();
      await settle();
      expect(state().phase, UpdatePhase.downloading);
      expect(state().percent, 50);
      repository.downloadGate!.complete();
      await update;
    });

    test('ketukan ganda hanya memulai satu unduhan', () async {
      await Future.wait([notifier().startUpdate(), notifier().startUpdate()]);
      expect(repository.downloads, 1);
      expect(updater.dialogs, hasLength(1));
    });

    test('unduhan gagal: tidak ada yang dipasang, bisa diulang', () async {
      repository.downloadProblem = UpdateProblem.downloadInterrupted;
      await notifier().startUpdate();
      expect(state().problem, UpdateProblem.downloadInterrupted);
      expect(state().release, isNotNull);
      expect(updater.installedPaths, isEmpty);

      repository.downloadProblem = null;
      await notifier().retry();
      expect(state().phase, UpdatePhase.installing);
    });

    test('berkas sudah tidak ada di server: ulangi dari cek update', () async {
      repository.downloadProblem = UpdateProblem.notFound;
      await notifier().startUpdate();
      repository.latest = testRelease('1.4.1');
      await notifier().retry();
      expect(state().phase, UpdatePhase.available);
      expect(state().release!.version.name, '1.4.1');
    });

    test('unduhan dibatalkan: kembali ke tawaran update', () async {
      repository.downloadGate = Completer<void>();
      final update = notifier().startUpdate();
      await settle();
      notifier().cancelDownload();
      await update;
      expect(state().phase, UpdatePhase.available);
      expect(updater.installedPaths, isEmpty);
    });

    test('dibatalkan saat berkas diperiksa: dialog Android tidak muncul',
        () async {
      updater.verifyGate = Completer<void>();
      final update = notifier().startUpdate();
      await settle();
      notifier().cancelDownload();
      updater.verifyGate!.complete();
      await update;
      expect(state().phase, UpdatePhase.available);
      expect(updater.installedPaths, isEmpty);
    });

    test('APK tidak cocok: pemasang Android tidak dibuka', () async {
      for (final problem in [
        UpdateProblem.signatureMismatch,
        UpdateProblem.wrongApk,
        UpdateProblem.incompatibleAndroid,
      ]) {
        updater.verifyProblem = problem;
        await notifier().startUpdate();
        expect(state().problem, problem);
      }
      expect(updater.installedPaths, isEmpty);
    });

    test('pemasangan dibatalkan di dialog Android', () async {
      await notifier().startUpdate();
      updater.dialogs.single.complete(InstallResult.cancelled);
      await settle();
      expect(state().problem, UpdateProblem.installCancelled);
    });

    test('dialog dibuka lagi: kabar dari dialog lama diabaikan', () async {
      await notifier().startUpdate();
      await notifier().startUpdate();
      expect(updater.dialogs, hasLength(2));

      updater.dialogs.first.complete(InstallResult.cancelled);
      await settle();
      expect(state().phase, UpdatePhase.installing);

      updater.dialogs.last.complete(InstallResult.storage);
      await settle();
      expect(state().problem, UpdateProblem.storage);
    });
  });

  group('izin memasang aplikasi', () {
    setUp(() async {
      updater.allowed = false;
      await notifier().check();
      await notifier().startUpdate();
    });

    test('ditanyakan sebelum mengunduh', () {
      expect(state().phase, UpdatePhase.needsPermission);
      expect(repository.downloads, 0);
    });

    test('diberikan: update langsung lanjut', () async {
      await notifier().grantPermission();
      expect(state().phase, UpdatePhase.installing);
    });

    test('ditolak: pesan jelas, tidak mengunduh, bisa dicoba lagi', () async {
      updater.grants = false;
      await notifier().grantPermission();
      expect(state().problem, UpdateProblem.permissionDenied);
      expect(repository.downloads, 0);

      updater.grants = true;
      await notifier().retry();
      expect(updater.permissionRequests, 2);
      expect(state().phase, UpdatePhase.installing);
    });
  });

  group('AppUpdater (jembatan ke Android)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(AppUpdater.channelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    Object? reply;

    setUp(() {
      calls.clear();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return reply;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });

    final expected = AppVersion.tryParse('1.4.0')!;

    test('hasil pemasangan diterjemahkan', () async {
      reply = {'status': 'cancelled', 'message': 'User rejected'};
      expect(await AppUpdater().install('/cache/a.apk'),
          InstallResult.cancelled);
      expect(calls.single.method, 'install');
      expect(calls.single.arguments, {'path': '/cache/a.apk'});

      reply = {'status': 'sesuatu yang baru'};
      expect(await AppUpdater().install('/cache/a.apk'), InstallResult.failed);
    });

    test('APK dengan tanda tangan lain ditolak', () async {
      reply = {
        'packageName': 'com.example.rutinku_flutter',
        'installedPackageName': 'com.example.rutinku_flutter',
        'versionName': '1.4.0',
        'versionCode': 17,
        'installedVersionCode': 16,
        'minSdk': 24,
        'deviceSdk': 34,
        'sameSignature': false,
      };
      await expectLater(
        AppUpdater().verify('/cache/a.apk', expected),
        throwsA(isA<UpdateException>().having(
            (e) => e.problem, 'problem', UpdateProblem.signatureMismatch)),
      );
      reply = {...reply! as Map, 'sameSignature': true};
      await AppUpdater().verify('/cache/a.apk', expected);
    });

    test('APK yang tidak terbaca Android ini', () async {
      reply = null;
      await expectLater(
        AppUpdater().verify('/cache/a.apk', expected),
        throwsA(isA<UpdateException>().having(
            (e) => e.problem, 'problem', UpdateProblem.incompatibleAndroid)),
      );
    });

    test('izin tanpa jawaban dianggap belum diberikan', () async {
      reply = null;
      expect(await AppUpdater().canInstall(), isFalse);
      expect(await AppUpdater().requestPermission(), isFalse);
    });
  });
}
