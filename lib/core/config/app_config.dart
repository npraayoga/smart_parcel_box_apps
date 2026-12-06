/// Sumber data yang dipakai aplikasi.
enum DataSource {
  /// Data palsu di memori. Tidak memanggil Firebase.initializeApp.
  mock,

  /// Implementasi sesuai kontrak (butuh google-services.json).
  firebase,
}

/// Asal PIN pada layar PIN.
enum PinSource {
  /// PIN acak palsu yang dibuat lokal (bawaan).
  mock,

  /// Server demo lokal: POST /api/pins/redeem dengan token `demo:<id>`.
  demoServer,
}

/// Konfigurasi tunggal aplikasi. Ubah di sini (atau lewat --dart-define)
/// untuk beralih implementasi tanpa menyentuh layar.
///
/// Contoh:
///   flutter run --dart-define=PIN_SOURCE=demoServer
///   flutter run --dart-define=API_BASE=http://192.168.1.10:3000
class AppConfig {
  const AppConfig._();

  static const _dataSource =
      String.fromEnvironment('DATA_SOURCE', defaultValue: 'mock');
  static const _pinSource =
      String.fromEnvironment('PIN_SOURCE', defaultValue: 'mock');

  /// Base URL server (tanpa /api). Emulator Android memakai 10.0.2.2.
  static const String apiBase =
      String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:3000');

  static DataSource get dataSource =>
      _dataSource == 'firebase' ? DataSource.firebase : DataSource.mock;

  static PinSource get pinSource =>
      _pinSource == 'demoServer' ? PinSource.demoServer : PinSource.mock;

  /// Penanda "Mode demo" ditampilkan selama bukan data Firebase sungguhan.
  static bool get isDemo => dataSource == DataSource.mock;

  // Kontrak PIN (docs/api.md).
  static const int pinLengthDigits = 6;
  /// Durasi PIN bawaan (menit) untuk data mock. Durasi sebenarnya ditentukan
  /// server dan dibaca dari `expiresAt`; di mock admin dapat mengubahnya.
  static const int defaultPinValidityMinutes = 30;
  static const int minPinValidityMinutes = 5;

  /// Maksimum 1 hari (permintaan dosen: mirip kode pembayaran/top up).
  static const int maxPinValidityMinutes = 1440;
}
