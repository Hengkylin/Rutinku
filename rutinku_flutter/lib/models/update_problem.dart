/// Alasan update gagal, beserta pesan untuk pengguna.
enum UpdateProblem {
  offline(
    'Tidak ada koneksi internet. Sambungkan HP ke internet, lalu coba lagi.',
  ),
  server(
    'Server update sedang tidak bisa dihubungi. Coba lagi beberapa menit lagi.',
  ),
  downloadInterrupted(
    'Unduhan terputus sebelum selesai. Periksa koneksi, lalu coba lagi.',
  ),
  notFound(
    'Berkas update ini sudah tidak ada di server. Cek update sekali lagi.',
  ),
  corrupted(
    'Berkas yang terunduh tidak sama dengan berkas rilisnya, jadi dihapus dan '
    'tidak dipasang. Coba unduh ulang.',
  ),
  storage(
    'Berkas update gagal disimpan. Pastikan penyimpanan HP masih lega, lalu '
    'coba lagi.',
  ),
  permissionDenied(
    'RutinKu belum boleh memasang update. Nyalakan "Izinkan dari sumber ini" '
    'untuk RutinKu di pengaturan, lalu kembali ke sini.',
  ),
  signatureMismatch(
    'Tanda tangan update ini berbeda dari RutinKu yang terpasang, jadi Android '
    'tidak bisa menimpanya. Cadangkan dulu lewat Cloud Sync, hapus RutinKu, '
    'lalu pasang versi baru dari github.com/Hengkylin/Rutinku/releases. Foto '
    'momen di HP ini ikut terhapus.',
    canRetry: false,
  ),
  wrongApk(
    'Berkas pada rilis ini bukan RutinKu versi baru, jadi tidak dipasang. '
    'Tunggu rilis berikutnya.',
    canRetry: false,
  ),
  incompatibleAndroid(
    'Versi baru ini tidak bisa dipasang di versi Android HP ini. RutinKu yang '
    'sekarang tetap bisa dipakai.',
    canRetry: false,
  ),
  installCancelled(
    'Pemasangan dibatalkan. Berkasnya masih tersimpan, jadi tidak perlu '
    'mengunduh ulang.',
  ),
  installBlocked(
    'HP ini memblokir pemasangan, misalnya lewat Play Protect atau aturan '
    'perangkat.',
  ),
  installFailed(
    'Android gagal memasang update. Coba lagi. Kalau tetap gagal, kirim isi '
    'Log Aplikasi ke pengembang.',
  ),
  unexpected(
    'Ada masalah saat memproses update. Coba lagi. Kalau tetap gagal, kirim '
    'isi Log Aplikasi ke pengembang.',
  ),
  unsupported(
    'Update dari dalam aplikasi hanya tersedia di Android.',
    canRetry: false,
  );

  const UpdateProblem(this.message, {this.canRetry = true});

  final String message;

  /// `false` jika mengulang langkah yang sama pasti gagal lagi.
  final bool canRetry;
}

class UpdateException implements Exception {
  const UpdateException(this.problem);

  final UpdateProblem problem;

  @override
  String toString() => problem.message;
}

/// Pengguna membatalkan unduhan; bukan kegagalan.
class UpdateCancelled implements Exception {
  const UpdateCancelled();
}
