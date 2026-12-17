import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../services/app_logger.dart';

/// Hasil membuka kamera untuk "Abadikan Momen".
enum CaptureStatus {
  /// Foto diambil dan disimpan permanen; lihat [CaptureResult.path].
  saved,

  /// Pengguna menutup kamera tanpa memotret.
  cancelled,

  /// Izin kamera ditolak (sekarang atau sebelumnya di Pengaturan HP).
  permissionDenied,

  /// Gagal karena hal lain (mis. penyimpanan penuh).
  failed,
}

class CaptureResult {
  const CaptureResult(this.status, [this.path]);

  final CaptureStatus status;

  /// Path file foto permanen; hanya ada jika [status] = [CaptureStatus.saved].
  final String? path;
}

class CameraHelper {
  static final _log = AppLogger.get('kamera');

  /// Kode error `image_picker` saat izin kamera ditolak / dibatasi.
  static const Set<String> _deniedCodes = {
    'camera_access_denied',
    'camera_access_restricted',
  };

  /// Membuka kamera, lalu menyimpan foto secara permanen di direktori dokumen
  /// aplikasi (nama file berbasis timestamp). Tidak pernah melempar exception:
  /// pembatalan, izin ditolak, dan kegagalan lain dibedakan lewat [CaptureResult].
  /// [store] dapat diganti di tes (default: salin ke direktori dokumen).
  static Future<CaptureResult> capture({
    ImagePicker? picker,
    Future<String> Function(XFile photo)? store,
  }) async {
    try {
      final photo = await (picker ?? ImagePicker()).pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (photo == null) {
        _log.info('Pengambilan foto dibatalkan');
        return const CaptureResult(CaptureStatus.cancelled);
      }
      final path = await (store ?? _storePermanently)(photo);
      return CaptureResult(CaptureStatus.saved, path);
    } on PlatformException catch (e, s) {
      if (_deniedCodes.contains(e.code)) {
        _log.warning('Izin kamera ditolak', e, s);
        return const CaptureResult(CaptureStatus.permissionDenied);
      }
      _log.warning('Gagal mengambil foto momen', e, s);
      return const CaptureResult(CaptureStatus.failed);
    } catch (e, s) {
      _log.warning('Gagal mengambil/menyimpan foto momen', e, s);
      return const CaptureResult(CaptureStatus.failed);
    }
  }

  static Future<String> _storePermanently(XFile photo) async {
    final directory = await getApplicationDocumentsDirectory();
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final saved = await File(photo.path).copy('${directory.path}/$fileName');
    return saved.path;
  }

  /// Pesan SnackBar untuk pengguna per hasil .
  static String messageFor(CaptureStatus status, String habitTitle) =>
      switch (status) {
        CaptureStatus.saved => 'Momen untuk "$habitTitle" berhasil diabadikan! 📸',
        CaptureStatus.cancelled => 'Pengambilan foto dibatalkan.',
        CaptureStatus.permissionDenied =>
          'Izin kamera ditolak. Aktifkan di Pengaturan HP → Aplikasi → '
              'RutinKu → Izin → Kamera.',
        CaptureStatus.failed => 'Gagal mengambil foto momen. Coba lagi.',
      };

  /// Versi lama: path foto, atau `null` jika batal/izin ditolak/gagal.
  static Future<String?> takePicture({ImagePicker? picker}) async =>
      (await capture(picker: picker)).path;

  /// Alias statis untuk takePicture()
  static Future<String?> captureMomentImage({ImagePicker? picker}) =>
      takePicture(picker: picker);
}
