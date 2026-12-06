/// Antarmuka lapisan data. Layar hanya bergantung pada file ini; implementasi
/// (Mock / Firebase) dipilih di `data/providers.dart`.
library;

import '../models/models.dart';

/// Akun contoh untuk tombol masuk cepat (hanya mock).
class DemoAccount {
  const DemoAccount({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;
}

abstract interface class AuthRepository {
  /// Akun contoh; kosong pada implementasi Firebase.
  List<DemoAccount> get demoAccounts;

  /// Sesi saat ini (null = belum masuk). Memancarkan lagi saat profil berubah
  /// (mis. admin menyetujui akun).
  Stream<Session?> watchSession();
  Session? get currentSession;

  Future<void> signInDemo(String demoId);
  Future<void> signIn({required String email, required String password});

  /// Membuat akun Auth baru (Email/Password).
  Future<void> signUp({required String email, required String password});
  Future<void> sendEmailVerification();

  /// Muat ulang status akun (untuk mengecek verifikasi email).
  Future<void> reload();

  /// POST /api/users/register. Aman dipanggil ulang.
  Future<void> registerProfile({required String name, required String room});

  /// Token untuk header Authorization pada endpoint server.
  Future<String> getIdToken();
  Future<void> signOut();
}

abstract interface class PackageRepository {
  /// packages where residentId == uid, orderBy createdAt desc.
  Stream<List<ParcelPackage>> watchMyPackages(String uid);

  /// GET /api/packages/{id}/photo → URL sementara (15 menit).
  Future<String> fetchPhotoUrl(String packageId);
}

abstract interface class PinRepository {
  /// POST /api/pins/redeem. PIN hanya dikembalikan sekali.
  Future<PinResult> redeemPin();
}

/// Durasi PIN penghuni. Lewat endpoint (bukan Firestore snapshots): dibaca
/// saat layar dibuka dan setelah menyimpan.
abstract interface class PinSettingsRepository {
  /// GET /api/pin-settings (penghuni aktif atau admin).
  Future<PinSettings> getSettings();

  /// PATCH /api/admin/pin-settings (admin). Mengembalikan nilai tersimpan.
  Future<int> setValidityMinutes(int minutes);
}

abstract interface class AccessLogRepository {
  /// Riwayat pribadi: accessLogs where userId == uid, orderBy at desc.
  Stream<List<AccessLog>> watchMyLogs(String uid);

  /// Khusus admin: semua log, terbaru dulu.
  Stream<List<AccessLog>> watchAllLogs();
}

abstract interface class BoxActivityRepository {
  /// boxActivity orderBy at desc limit 50.
  Stream<List<BoxActivity>> watchRecent();
}

abstract interface class UserAdminRepository {
  /// Khusus admin: users where role == resident (semua status).
  Stream<List<AppUser>> watchResidents();

  /// PATCH /api/admin/users/{uid}. Isi salah satu atau gabungan. Daftar ikut
  /// diperbarui lewat stream, jadi respons server tidak dipakai.
  Future<void> updateUser(
    String uid, {
    UserStatus? status,
    String? name,
    String? room,
  });
}

abstract interface class BoxRepository {
  Stream<BoxStatus> watchStatus();


  /// POST /api/admin/master-pin. [pin] 8 digit, atau null untuk PIN acak
  /// yang dikembalikan sekali. Mengembalikan PIN hanya bila dibuat acak.
  Future<String?> setMasterPin({String? pin});
}
