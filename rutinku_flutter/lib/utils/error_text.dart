/// Pesan error untuk pengguna: tanpa awalan teknis "Exception: ".
///
/// Satu-satunya tempat aturan ini (P9). Dipakai UI (lewat `app_snackbar.dart`)
/// maupun repository, jadi sengaja tidak bergantung pada Flutter — jangan
/// menulis ulang `toString().replaceFirst('Exception: ', '')` di file lain.
String errorText(Object error) =>
    error.toString().replaceFirst('Exception: ', '');
