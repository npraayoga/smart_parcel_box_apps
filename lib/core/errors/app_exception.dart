/// Galat aplikasi dengan pesan yang sudah ramah untuk pengguna (bahasa Indonesia).
class AppException implements Exception {
  const AppException(this.message, {this.statusCode});

  final String message;

  /// Kode HTTP bila berasal dari server (401/403/429, dst).
  final int? statusCode;

  @override
  String toString() => message;
}

/// Ubah galat apa pun menjadi pesan yang aman ditampilkan.
String friendlyError(Object error) {
  if (error is AppException) return error.message;
  return 'Terjadi kesalahan. Silakan coba lagi.';
}
