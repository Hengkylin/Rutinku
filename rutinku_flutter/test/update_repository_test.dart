import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rutinku_flutter/models/app_release.dart';
import 'package:rutinku_flutter/models/app_version.dart';
import 'package:rutinku_flutter/models/update_problem.dart';
import 'package:rutinku_flutter/repositories/update_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/update_fakes.dart';
import 'update_model_test.dart' show githubRelease;

/// Tanpa jaringan: server diganti [MockClient], cache diganti folder sementara.
void main() {
  late Directory cache;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = await Directory.systemTemp.createTemp('rutinku_update_test');
  });
  tearDown(() => cache.delete(recursive: true));

  UpdateRepository repository(
    http.Client client, {
    Duration timeout = const Duration(seconds: 5),
  }) =>
      UpdateRepository(
        client: client,
        cacheDirectory: () async => cache,
        requestTimeout: timeout,
        stallTimeout: timeout,
      );

  Matcher fails(UpdateProblem problem) => throwsA(
        isA<UpdateException>().having((e) => e.problem, 'problem', problem),
      );

  http.Client offline() => MockClient((_) async =>
      throw http.ClientException('SocketException: Failed host lookup'));

  group('fetchLatestStable', () {
    http.Client replying(Object body, [int status = 200]) => MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(body is String ? body : jsonEncode(body)),
            status,
          ),
        );

    test('memilih versi stabil tertinggi, bukan yang terbit terakhir', () async {
      late http.Request sent;
      final client = MockClient((request) async {
        sent = request;
        return http.Response.bytes(
          utf8.encode(jsonEncode([
            githubRelease(tag: 'dev-latest', prerelease: true),
            githubRelease(tag: 'v1.3.2'), // perbaikan untuk versi lama
            githubRelease(tag: 'v2.0.0', draft: true),
            githubRelease(tag: 'v1.10.0', body: '* Tema gelap'),
            githubRelease(tag: 'v1.9.0'),
          ])),
          200,
        );
      });
      final latest = await repository(client).fetchLatestStable();

      expect(latest!.version.name, '1.10.0');
      expect(latest.notes, '• Tema gelap');
      expect(sent.url.scheme, 'https');
      expect(sent.url.host, 'api.github.com');
      expect(sent.url.path, '/repos/Hengkylin/Rutinku/releases');
      expect(sent.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('authorization')));
    });

    test('tidak ada rilis stabil -> null', () async {
      expect(await repository(replying([])).fetchLatestStable(), isNull);
      expect(
        await repository(replying([githubRelease(prerelease: true)]))
            .fetchLatestStable(),
        isNull,
      );
    });

    test('offline', () {
      expect(repository(offline()).fetchLatestStable(),
          fails(UpdateProblem.offline));
    });

    test('server tidak menjawab -> berhenti menunggu', () {
      final silent = MockClient((_) => Completer<http.Response>().future);
      expect(
        repository(silent, timeout: const Duration(milliseconds: 20))
            .fetchLatestStable(),
        fails(UpdateProblem.offline),
      );
    });

    test('batas permintaan GitHub dan balasan rusak -> masalah server', () {
      expect(repository(replying('{}', 403)).fetchLatestStable(),
          fails(UpdateProblem.server));
      expect(repository(replying('<html>')).fetchLatestStable(),
          fails(UpdateProblem.server));
      expect(repository(replying({'message': 'x'})).fetchLatestStable(),
          fails(UpdateProblem.server));
    });
  });

  group('download', () {
    final apk = List<int>.generate(4000, (i) => i % 251);
    final release = testRelease(
      '1.4.0',
      size: apk.length,
      sha256: sha256.convert(apk).toString(),
    );
    final fileServer =
        Uri.parse('https://release-assets.githubusercontent.com/berkas?x=1');

    /// GitHub mengalihkan ke server berkas, yang mengirim [body] per bagian.
    http.Client serving(
      Stream<List<int>> Function() body, {
      Uri? redirectTo,
      List<Uri>? visited,
    }) =>
        MockClient.streaming((request, _) async {
          visited?.add(request.url);
          expect(request.followRedirects, isFalse);
          if (request.url.host == 'github.com') {
            return http.StreamedResponse(const Stream.empty(), 302, headers: {
              'location': (redirectTo ?? fileServer).toString(),
            });
          }
          return http.StreamedResponse(body(), 200);
        });

    Stream<List<int>> chunks([int? until]) async* {
      for (var i = 0; i < (until ?? apk.length); i += 1000) {
        yield apk.sublist(i, i + 1000);
      }
    }

    List<String> filesInCache() => cache
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toList();

    test('berkas utuh tersimpan dan progresnya dilaporkan', () async {
      final progress = <int>[];
      final file = await repository(serving(chunks))
          .download(release, onProgress: progress.add);

      expect(await file.readAsBytes(), apk);
      expect(progress, [1000, 2000, 3000, 4000]);
      expect(filesInCache(), ['rutinku-1.4.0.apk']);
    });

    test('berkas yang sudah lengkap tidak diunduh lagi', () async {
      await repository(serving(chunks)).download(release, onProgress: (_) {});

      final again = await repository(offline())
          .download(release, onProgress: (_) {});
      expect(await again.readAsBytes(), apk);
    });

    test('berkas lama yang berubah diunduh ulang', () async {
      final repo = repository(serving(chunks));
      final file = await repo.download(release, onProgress: (_) {});
      await file.writeAsBytes(List.filled(apk.length, 7));

      final again = await repo.download(release, onProgress: (_) {});
      expect(await again.readAsBytes(), apk);
    });

    test('isi tidak cocok dengan sidik jari -> dihapus', () async {
      final tampered = [...apk]..[10] ^= 1;
      await expectLater(
        repository(serving(() => Stream.value(tampered)))
            .download(release, onProgress: (_) {}),
        fails(UpdateProblem.corrupted),
      );
      expect(filesInCache(), isEmpty);
    });

    test('berkas lebih besar dari seharusnya dihentikan', () async {
      await expectLater(
        repository(serving(() => Stream.value([...apk, 1])))
            .download(release, onProgress: (_) {}),
        fails(UpdateProblem.corrupted),
      );
      expect(filesInCache(), isEmpty);
    });

    test('koneksi putus di tengah unduhan', () async {
      Stream<List<int>> broken() async* {
        yield* chunks(2000);
        throw http.ClientException('Connection closed while receiving data');
      }

      await expectLater(
        repository(serving(broken)).download(release, onProgress: (_) {}),
        fails(UpdateProblem.downloadInterrupted),
      );
      await expectLater(
        repository(serving(() => chunks(2000)))
            .download(release, onProgress: (_) {}),
        fails(UpdateProblem.downloadInterrupted),
      );
      expect(filesInCache(), isEmpty);
    });

    test('server berhenti mengirim -> unduhan tidak menggantung', () async {
      final stuck = StreamController<List<int>>()..add(apk.sublist(0, 1000));
      addTearDown(stuck.close);
      await expectLater(
        repository(
          serving(() => stuck.stream),
          timeout: const Duration(milliseconds: 50),
        ).download(release, onProgress: (_) {}),
        fails(UpdateProblem.downloadInterrupted),
      );
    });

    test('offline sejak awal dan berkas yang sudah dihapus', () async {
      await expectLater(
        repository(offline()).download(release, onProgress: (_) {}),
        fails(UpdateProblem.offline),
      );
      await expectLater(
        repository(MockClient((_) async => http.Response('', 404)))
            .download(release, onProgress: (_) {}),
        fails(UpdateProblem.notFound),
      );
    });

    test('penyimpanan tidak bisa ditulis', () async {
      final repo = UpdateRepository(
        client: serving(chunks),
        cacheDirectory: () async =>
            throw const FileSystemException('No space left on device'),
      );
      await expectLater(
        repo.download(release, onProgress: (_) {}),
        fails(UpdateProblem.storage),
      );
    });

    test('dibatalkan pengguna: berhenti dan tidak meninggalkan berkas',
        () async {
      final cancel = Completer<void>();
      await expectLater(
        repository(serving(chunks)).download(
          release,
          cancel: cancel.future,
          onProgress: (_) {
            if (!cancel.isCompleted) cancel.complete();
          },
        ),
        throwsA(isA<UpdateCancelled>()),
      );
      expect(filesInCache(), isEmpty);
    });

    test('pengalihan ke luar GitHub atau ke HTTP tidak diikuti', () async {
      for (final target in [
        'https://contoh.id/rutinku.apk',
        'http://release-assets.githubusercontent.com/rutinku.apk',
        'https://githubusercontent.com.contoh.id/rutinku.apk',
      ]) {
        final visited = <Uri>[];
        await expectLater(
          repository(serving(chunks,
                  redirectTo: Uri.parse(target), visited: visited))
              .download(release, onProgress: (_) {}),
          fails(UpdateProblem.server),
        );
        expect(visited.map((u) => u.host), ['github.com'], reason: target);
      }
    });

    test('cleanUp menghapus APK lama', () async {
      final repo = repository(serving(chunks));
      await repo.download(release, onProgress: (_) {});
      await repo.cleanUp();
      expect(filesInCache(), isEmpty);
      await repo.cleanUp(); // tidak melempar jika sudah kosong
    });
  });

  group('catatan', () {
    final now = DateTime(2026, 12, 29, 9);
    final version = AppVersion.tryParse('1.4.0')!;

    test('hasil pengecekan terakhir bertahan', () async {
      final repo = repository(offline());
      expect(await repo.savedRelease(), isNull);
      expect(await repo.checkedAt(), isNull);

      await repo.saveCheck(testRelease('1.4.0'), now);
      expect((await repo.savedRelease())!.version, version);
      expect(await repo.checkedAt(), now);

      await repo.saveCheck(null, now);
      expect(await repo.savedRelease(), isNull);
    });

    test('penundaan hanya untuk versi itu dan sampai waktunya', () async {
      final repo = repository(offline());
      expect(await repo.isSnoozed(version, now), isFalse);
      await repo.snooze(version, now.add(const Duration(days: 3)));

      expect(await repo.isSnoozed(version, now), isTrue);
      expect(await repo.isSnoozed(AppVersion.tryParse('1.4.1')!, now), isFalse);
      expect(
        await repo.isSnoozed(version, now.add(const Duration(days: 3))),
        isFalse,
      );
    });

    test('catatan rusak dianggap tidak ada', () async {
      SharedPreferences.setMockInitialValues({
        UpdateRepository.releaseKey: '{rusak',
        UpdateRepository.checkedAtKey: 'kemarin',
      });
      final repo = repository(offline());
      expect(await repo.savedRelease(), isNull);
      expect(await repo.checkedAt(), isNull);
    });

    test('data rutinitas dan sesi tidak tersentuh', () async {
      SharedPreferences.setMockInitialValues({
        'rutinku_habits': '[]',
        'rutinku_session_started_at': '2026-12-28T08:00:00',
      });
      final repo = repository(offline());
      await repo.saveCheck(testRelease('1.4.0'), now);
      await repo.snooze(version, now);
      await repo.saveCheck(null, now);
      await repo.cleanUp();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('rutinku_habits'), '[]');
      expect(prefs.getString('rutinku_session_started_at'),
          '2026-12-28T08:00:00');
    });
  });

  test('alamat rilis memakai repo yang sama dengan pemeriksa alamat APK', () {
    expect(UpdateRepository.releasesUrl.path,
        contains(AppRelease.repository));
  });
}
