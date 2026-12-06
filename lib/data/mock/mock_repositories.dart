import 'dart:math';

import '../../core/config/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'mock_database.dart';

final _rng = Random.secure();

String _randomDigits(int n) =>
    List.generate(n, (_) => _rng.nextInt(10)).join();

/// Batas per jam, meniru server (429 bila terlampaui).
void _checkRate(List<DateTime> history, int max) {
  final cutoff = DateTime.now().subtract(const Duration(hours: 1));
  history.removeWhere((t) => t.isBefore(cutoff));
  if (history.length >= max) {
    throw const AppException(
      'Terlalu sering. Silakan coba lagi nanti.',
      statusCode: 429,
    );
  }
  history.add(DateTime.now());
}

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._db);

  final MockDatabase _db;

  @override
  List<DemoAccount> get demoAccounts => const [
        DemoAccount(
          id: MockDatabase.demoResidentId,
          title: 'Penghuni',
          subtitle: 'Rina A. · Kamar 01',
        ),
        DemoAccount(
          id: MockDatabase.demoAdminId,
          title: 'Admin',
          subtitle: 'Kelola penghuni dan kotak',
        ),
      ];

  @override
  Stream<Session?> watchSession() => _db.watch(_db.currentSession);

  @override
  Session? get currentSession => _db.currentSession();

  @override
  Future<void> signInDemo(String demoId) async {
    if (!_db.accounts.containsKey(demoId)) {
      throw const AppException('Akun contoh tidak ditemukan.');
    }
    _db.currentUid = demoId;
    _db.notify();
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final account = _db.accounts.values
        .where((a) => a.email.toLowerCase() == email.trim().toLowerCase())
        .firstOrNull;
    if (account == null || account.password != password) {
      throw const AppException('Email atau kata sandi salah.');
    }
    _db.currentUid = account.uid;
    _db.notify();
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final exists = _db.accounts.values
        .any((a) => a.email.toLowerCase() == email.trim().toLowerCase());
    if (exists) {
      throw const AppException('Email sudah terdaftar.');
    }
    final uid = 'user-${_db.accounts.length + 1}-${_randomDigits(4)}';
    _db.accounts[uid] = MockAccount(
      uid: uid,
      email: email.trim(),
      password: password,
      verified: false,
    );
    _db.currentUid = uid;
    _db.notify();
  }

  @override
  Future<void> sendEmailVerification() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  /// Simulasi: di mock, memuat ulang dianggap tautan verifikasi sudah diklik.
  @override
  Future<void> reload() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final uid = _db.currentUid;
    if (uid != null) {
      _db.accounts[uid]?.verified = true;
      _db.notify();
    }
  }

  @override
  Future<void> registerProfile({
    required String name,
    required String room,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final uid = _db.currentUid;
    final account = uid == null ? null : _db.accounts[uid];
    if (uid == null || account == null) {
      throw const AppException('Sesi berakhir. Silakan masuk lagi.',
          statusCode: 401);
    }
    if (!account.verified) {
      throw const AppException('Verifikasi email Anda terlebih dahulu.',
          statusCode: 403);
    }
    // Aman dipanggil ulang: profil yang sudah ada tidak ditimpa.
    if (_db.users.containsKey(uid)) return;
    _db.users[uid] = AppUser(
      id: uid,
      name: name.trim(),
      room: room.trim(),
      label: MockDatabase.makeLabel(name, room.trim()),
      role: UserRole.resident,
      status: UserStatus.pending,
      email: account.email,
      createdAt: DateTime.now(),
    );
    _db.notify();
  }

  @override
  Future<String> getIdToken() async {
    final uid = _db.currentUid;
    if (uid == null) {
      throw const AppException('Silakan masuk terlebih dahulu.',
          statusCode: 401);
    }
    // Format token server demo: demo:<id penghuni>.
    return 'demo:$uid';
  }

  @override
  Future<void> signOut() async {
    _db.currentUid = null;
    _db.notify();
  }
}

class MockPackageRepository implements PackageRepository {
  MockPackageRepository(this._db);

  final MockDatabase _db;

  @override
  Stream<List<ParcelPackage>> watchMyPackages(String uid) => _db.watch(() {
        final list = _db.packages.where((p) => p.residentId == uid).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });

  @override
  Future<String> fetchPhotoUrl(String packageId) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final pkg = _db.packages.where((p) => p.id == packageId).firstOrNull;
    if (pkg == null || !pkg.hasPhoto) {
      throw const AppException('Foto tidak tersedia.', statusCode: 404);
    }
    // Skema khusus mock: widget foto menampilkan gambar placeholder lokal.
    return 'mock://photo/$packageId';
  }
}

class MockPinRepository implements PinRepository {
  MockPinRepository(this._db);

  final MockDatabase _db;

  @override
  Future<PinResult> redeemPin() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final uid = _db.currentUid;
    final user = uid == null ? null : _db.users[uid];
    if (user == null) {
      throw const AppException('Silakan masuk terlebih dahulu.',
          statusCode: 401);
    }
    if (user.status == UserStatus.pending) {
      throw const AppException('Akun menunggu persetujuan admin.',
          statusCode: 403);
    }
    if (user.status == UserStatus.inactive) {
      throw const AppException('Akun tidak aktif.', statusCode: 403);
    }
    _checkRate(_db.pinRequests, 6);
    // PIN tidak disimpan di mana pun; hanya dikembalikan sekali.
    final validFor = Duration(minutes: _db.pinValidityMinutes);
    return PinResult(
      pin: _randomDigits(AppConfig.pinLengthDigits),
      expiresAt: DateTime.now().add(validFor),
      validFor: validFor,
    );
  }
}

/// Meniru kontrak server: batas 5–1440, 400 bila di luar batas,
/// 429 bila lebih dari 10 perubahan per jam.
class MockPinSettingsRepository implements PinSettingsRepository {
  MockPinSettingsRepository(this._db);

  final MockDatabase _db;

  @override
  Future<PinSettings> getSettings() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return PinSettings(
      ttlMinutes: _db.pinValidityMinutes,
      minMinutes: AppConfig.minPinValidityMinutes,
      maxMinutes: AppConfig.maxPinValidityMinutes,
    );
  }

  @override
  Future<int> setValidityMinutes(int minutes) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (minutes < AppConfig.minPinValidityMinutes ||
        minutes > AppConfig.maxPinValidityMinutes) {
      throw AppException(
        'Durasi PIN harus antara ${AppConfig.minPinValidityMinutes} dan '
        '${AppConfig.maxPinValidityMinutes} menit.',
        statusCode: 400,
      );
    }
    _checkRate(_db.pinSettingChanges, 10);
    _db.pinValidityMinutes = minutes;
    return minutes;
  }
}

class MockAccessLogRepository implements AccessLogRepository {
  MockAccessLogRepository(this._db);

  final MockDatabase _db;

  List<AccessLog> _sorted(Iterable<AccessLog> logs) =>
      logs.toList()..sort((a, b) => b.at.compareTo(a.at));

  @override
  Stream<List<AccessLog>> watchMyLogs(String uid) =>
      _db.watch(() => _sorted(_db.logs.where((l) => l.userId == uid)));

  @override
  Stream<List<AccessLog>> watchAllLogs() => _db.watch(() => _sorted(_db.logs));
}

class MockBoxActivityRepository implements BoxActivityRepository {
  MockBoxActivityRepository(this._db);

  final MockDatabase _db;

  @override
  Stream<List<BoxActivity>> watchRecent() => _db.watch(() {
        final list = [..._db.activities]..sort((a, b) => b.at.compareTo(a.at));
        return list.take(50).toList();
      });
}

class MockUserAdminRepository implements UserAdminRepository {
  MockUserAdminRepository(this._db);

  final MockDatabase _db;

  @override
  Stream<List<AppUser>> watchResidents() => _db.watch(() {
        final list = _db.users.values
            .where((u) => u.role == UserRole.resident)
            .toList()
          ..sort((a, b) => a.room.compareTo(b.room));
        return list;
      });

  @override
  Future<void> updateUser(
    String uid, {
    UserStatus? status,
    String? name,
    String? room,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final user = _db.users[uid];
    // Target harus penghuni (404 untuk admin), sesuai kontrak.
    if (user == null || user.role != UserRole.resident) {
      throw const AppException('Penghuni tidak ditemukan.', statusCode: 404);
    }
    final newName = name?.trim() ?? user.name;
    final newRoom = room?.trim() ?? user.room;
    final updated = user.copyWith(
      name: newName,
      room: newRoom,
      label: MockDatabase.makeLabel(newName, newRoom),
      status: status,
    );
    _db.users[uid] = updated;
    _db.notify();
  }
}

class MockBoxRepository implements BoxRepository {
  MockBoxRepository(this._db);

  final MockDatabase _db;

  @override
  Stream<BoxStatus> watchStatus() => _db.watch(
        () => BoxStatus(
          boxId: MockDatabase.boxId,
          online: _db.boxOnline,
          lastSeen: _db.boxLastSeen,
        ),
      );

  @override
  Future<String?> setMasterPin({String? pin}) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (pin != null && !RegExp(r'^\d{8}$').hasMatch(pin)) {
      throw const AppException('PIN master harus 8 digit angka.',
          statusCode: 400);
    }
    _checkRate(_db.masterPinRequests, 5);
    // PIN tidak disimpan; PIN acak hanya dikembalikan sekali.
    return pin == null ? _randomDigits(8) : null;
  }
}
