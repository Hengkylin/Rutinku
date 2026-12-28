import 'package:flutter_test/flutter_test.dart';
import 'package:rutinku_flutter/models/app_release.dart';
import 'package:rutinku_flutter/models/app_version.dart';
import 'package:rutinku_flutter/models/update_problem.dart';
import 'package:rutinku_flutter/services/app_updater.dart';
import 'package:rutinku_flutter/utils/release_notes.dart';

/// Satu rilis seperti balasan API GitHub.
Map<String, dynamic> githubRelease({
  String tag = 'v1.4.0',
  bool draft = false,
  bool prerelease = false,
  String body = '',
  String? url,
  String name = 'RutinKu-v1.4.0.apk',
  Object? digest = 'sha256:'
      '5f5b8f7fc335fff53ad58c4c89c473fd75f14d7efce250a1f23a4462972836f6',
}) =>
    {
      'tag_name': tag,
      'draft': draft,
      'prerelease': prerelease,
      'body': body,
      'assets': [
        {
          'name': name,
          'size': 60921943,
          'digest': digest,
          'browser_download_url': url ??
              'https://github.com/Hengkylin/Rutinku/releases/download/$tag/$name',
        },
      ],
    };

void main() {
  AppVersion v(String text) => AppVersion.tryParse(text)!;

  group('AppVersion', () {
    test('membaca tag rilis dan versi pubspec', () {
      expect(v('v1.4.0'), const AppVersion(1, 4, 0));
      expect(v('1.3.1+16'), const AppVersion(1, 3, 1, build: 16));
      expect(v('v1.0.0-rc.2').preRelease, 'rc.2');
      expect(v('1.3.1+16').name, '1.3.1');
      expect(v('1.3.1+16').toString(), '1.3.1+16');
    });

    test('bukan nomor versi -> null', () {
      for (final text in ['dev-latest', '', '1.4', 'v1.4.0.1', 'versi 1.4.0']) {
        expect(AppVersion.tryParse(text), isNull, reason: text);
      }
      expect(AppVersion.tryParse(null), isNull);
    });

    test('urutan versi dibandingkan sebagai angka, bukan teks', () {
      const ascending = [
        '1.0.0-rc.1',
        '1.0.0-rc.2',
        '1.0.0-rc.10',
        '1.0.0',
        '1.3.1',
        '1.3.10',
        '1.10.0',
        '2.0.0',
      ];
      for (var i = 0; i < ascending.length; i++) {
        for (var j = 0; j < ascending.length; j++) {
          expect(
            v(ascending[i]).isNewerThan(v(ascending[j])),
            i > j,
            reason: '${ascending[i]} vs ${ascending[j]}',
          );
        }
      }
    });

    test('nomor build hanya dipakai jika kedua sisi menyebutkannya', () {
      expect(v('v1.3.1').isNewerThan(v('1.3.1+16')), isFalse);
      expect(v('1.3.1+16').isNewerThan(v('v1.3.1')), isFalse);
      expect(v('1.3.1+17').isNewerThan(v('1.3.1+16')), isTrue);
      expect(v('v1.3.2').isNewerThan(v('1.3.1+16')), isTrue);
    });
  });

  group('AppRelease dari GitHub', () {
    test('rilis stabil dengan APK diterima', () {
      final release = AppRelease.fromGitHub(githubRelease())!;
      expect(release.version.name, '1.4.0');
      expect(release.apkSize, 60921943);
      expect(release.sha256, startsWith('5f5b8f7f'));
      expect(release.apkUrl.host, 'github.com');
    });

    test('draft, pra-rilis, dev-latest, dan rc tidak ditawarkan', () {
      expect(AppRelease.fromGitHub(githubRelease(draft: true)), isNull);
      expect(AppRelease.fromGitHub(githubRelease(prerelease: true)), isNull);
      expect(AppRelease.fromGitHub(githubRelease(tag: 'dev-latest')), isNull);
      // v1.0.0-rc.1 pernah terbit tanpa tanda pre-release.
      expect(AppRelease.fromGitHub(githubRelease(tag: 'v1.5.0-rc.1')), isNull);
    });

    test('tanpa APK atau tanpa sidik jari -> tidak ditawarkan', () {
      expect(AppRelease.fromGitHub(githubRelease(name: 'catatan.txt')), isNull);
      expect(AppRelease.fromGitHub(githubRelease(digest: null)), isNull);
      expect(AppRelease.fromGitHub(githubRelease(digest: 'md5:abc')), isNull);
      expect(AppRelease.fromGitHub({'tag_name': 'v1.4.0'}), isNull);
    });

    test('alamat di luar rilis repo ini atau tanpa HTTPS ditolak', () {
      for (final url in [
        'http://github.com/Hengkylin/Rutinku/releases/download/v1.4.0/a.apk',
        'https://github.com/orang-lain/Rutinku/releases/download/v1/a.apk',
        'https://github.com.contoh.id/Hengkylin/Rutinku/releases/download/a.apk',
        'https://contoh.id/Hengkylin/Rutinku/releases/download/v1.4.0/a.apk',
        'https://github.com/Hengkylin/Rutinku/releases/download/../../../x/a.apk',
      ]) {
        expect(AppRelease.fromGitHub(githubRelease(url: url)), isNull,
            reason: url);
      }
    });

    test('disimpan dan dibaca lagi tanpa berubah', () {
      final release = AppRelease.fromGitHub(githubRelease(body: '* Baru'))!;
      final copy = AppRelease.fromMap(release.toMap())!;
      expect(copy.toMap(), release.toMap());
      expect(AppRelease.fromMap({...release.toMap(), 'url': 'https://x.id'}),
          isNull);
    });
  });

  group('Catatan rilis', () {
    test('catatan otomatis GitHub menjadi teks yang bisa dibaca pengguna', () {
      const markdown = "## What's Changed\r\n"
          '* Rilis v1.3.0 ke main: 222 unit test by @Hengkylin in '
          'https://github.com/Hengkylin/Rutinku/pull/14\r\n'
          '\r\n'
          '## New Contributors\r\n'
          '* @Hengkylin made their first contribution in https://x/11\r\n'
          '\r\n'
          '**Full Changelog**: https://github.com/x/compare/v1.2.0...v1.3.1';
      expect(releaseNotesText(markdown), '• Rilis v1.3.0 ke main: 222 unit test');
    });

    test('catatan tulisan sendiri: judul, tebal, dan tautan dirapikan', () {
      const markdown = '<!-- internal -->\n### Baru\n\n\n- **Tema gelap** di '
          '[Milikku](https://x.id)\n- Pakai `Sistem`\n\n### Perbaikan\nSinkron';
      expect(
        releaseNotesText(markdown),
        'Baru\n\n• Tema gelap di Milikku\n• Pakai Sistem\n\nPerbaikan\nSinkron',
      );
    });

    test('hanya tautan perbandingan -> kosong', () {
      expect(releaseNotesText('**Full Changelog**: https://x/compare/a...b'), '');
      expect(releaseNotesText(''), '');
    });
  });

  group('ApkInfo: APK yang tidak cocok ditolak', () {
    UpdateProblem? problem([Map<Object?, Object?> changes = const {}]) =>
        ApkInfo.fromMap({
          'packageName': 'com.example.rutinku_flutter',
          'installedPackageName': 'com.example.rutinku_flutter',
          'versionName': '1.4.0',
          'versionCode': 17,
          'installedVersionCode': 16,
          'minSdk': 24,
          'deviceSdk': 34,
          'sameSignature': true,
          ...changes,
        }).problemFor(v('v1.4.0'));

    test('APK yang benar lolos', () => expect(problem(), isNull));

    test('tanda tangan berbeda', () {
      expect(problem({'sameSignature': false}), UpdateProblem.signatureMismatch);
    });

    test('tanda tangan tidak terbaca: keputusan diserahkan ke Android', () {
      expect(problem({'sameSignature': null}), isNull);
    });

    test('aplikasi lain, versi lain, atau build lebih lama', () {
      expect(problem({'packageName': 'com.lain'}), UpdateProblem.wrongApk);
      expect(problem({'packageName': null, 'installedPackageName': null}),
          UpdateProblem.wrongApk);
      expect(problem({'versionName': '1.3.1'}), UpdateProblem.wrongApk);
      expect(problem({'versionCode': 15}), UpdateProblem.wrongApk);
    });

    test('butuh Android yang lebih baru', () {
      expect(problem({'minSdk': 35}), UpdateProblem.incompatibleAndroid);
    });
  });

  test('setiap kegagalan punya pesan tanpa istilah teknis', () {
    for (final problem in UpdateProblem.values) {
      expect(problem.message, isNotEmpty);
      expect(problem.message, isNot(contains('Exception')));
      expect(problem.message, isNot(contains('—')));
      expect(UpdateException(problem).toString(), problem.message);
    }
    for (final result in InstallResult.values) {
      expect(result.problem == null, result == InstallResult.success);
    }
  });
}
