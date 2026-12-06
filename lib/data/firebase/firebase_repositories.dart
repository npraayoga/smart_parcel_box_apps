import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/errors/app_exception.dart';
import '../http/api_client.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firestore_mappers.dart';

/// Klien hanya MEMBACA Firestore. Semua penulisan lewat server (docs/api.md).

class FirebasePackageRepository implements PackageRepository {
  FirebasePackageRepository(this._fs, this._api);

  final FirebaseFirestore _fs;
  final ApiClient _api;

  @override
  Stream<List<ParcelPackage>> watchMyPackages(String uid) => _fs
      .collection('packages')
      .where('residentId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(packageFromDoc).toList());

  @override
  Future<String> fetchPhotoUrl(String packageId) async {
    // URL berlaku 15 menit; tidak di-cache, diminta ulang setiap dibuka
    // (dan bila gambar gagal dimuat karena 403/kedaluwarsa).
    final body = await _api.send('GET', '/api/packages/$packageId/photo');
    final url = body['url'];
    if (url is! String) {
      throw const AppException('Respons server tidak sesuai.');
    }
    // Bisa relatif; tautan sudah bertanda tangan, tanpa header Authorization.
    return _api.resolveUrl(url);
  }
}

class FirebaseAccessLogRepository implements AccessLogRepository {
  FirebaseAccessLogRepository(this._fs);

  final FirebaseFirestore _fs;

  @override
  Stream<List<AccessLog>> watchMyLogs(String uid) => _fs
      .collection('accessLogs')
      .where('userId', isEqualTo: uid)
      .orderBy('at', descending: true)
      .snapshots()
      .map((s) => s.docs.map(accessLogFromDoc).toList());

  /// Khusus admin. Dibatasi 200 terbaru agar daftar tetap ringan.
  @override
  Stream<List<AccessLog>> watchAllLogs() => _fs
      .collection('accessLogs')
      .orderBy('at', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(accessLogFromDoc).toList());
}

class FirebaseBoxActivityRepository implements BoxActivityRepository {
  FirebaseBoxActivityRepository(this._fs);

  final FirebaseFirestore _fs;

  @override
  Stream<List<BoxActivity>> watchRecent() => _fs
      .collection('boxActivity')
      .orderBy('at', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(boxActivityFromDoc).toList());
}

class FirebaseUserAdminRepository implements UserAdminRepository {
  FirebaseUserAdminRepository(this._fs, this._api);

  final FirebaseFirestore _fs;
  final ApiClient _api;

  @override
  Stream<List<AppUser>> watchResidents() => _fs
      .collection('users')
      .where('role', isEqualTo: 'resident')
      .snapshots()
      .map((s) {
        final list = s.docs.map(userFromDoc).toList()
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
    final body = <String, dynamic>{
      if (status != null)
        'status': status == UserStatus.active ? 'active' : 'inactive',
      if (name != null) 'name': name.trim(),
      if (room != null) 'room': room.trim(),
    };
    if (body.isEmpty) return;
    await _api.send('PATCH', '/api/admin/users/$uid', body: body);
    // Daftar diperbarui otomatis lewat snapshots().
  }
}

class FirebaseBoxRepository implements BoxRepository {
  FirebaseBoxRepository(this._fs, this._api);

  final FirebaseFirestore _fs;
  final ApiClient _api;
  String? _boxId;

  /// boxId dari GET /api/meta (tidak ditulis keras di aplikasi).
  Future<String> _loadBoxId() async {
    final cached = _boxId;
    if (cached != null) return cached;
    final body = await _api.send('GET', '/api/meta');
    final id = body['boxId'];
    if (id is! String || id.isEmpty) {
      throw const AppException('Respons server tidak sesuai.');
    }
    return _boxId = id;
  }

  @override
  Stream<BoxStatus> watchStatus() async* {
    final id = await _loadBoxId();
    yield* _fs.collection('boxes').doc(id).snapshots().map((s) {
      final m = s.data() ?? const <String, dynamic>{};
      return BoxStatus(
        boxId: id,
        online: m['online'] == true,
        lastSeen: tsOrNull(m['lastSeen']),
      );
    });
  }

  @override
  Future<String?> setMasterPin({String? pin}) async {
    final body = await _api.send(
      'POST',
      '/api/admin/master-pin',
      body: pin == null ? <String, dynamic>{} : {'pin': pin},
    );
    if (pin != null) return null;
    // PIN acak dikembalikan sekali oleh server.
    final random = body['pin'];
    if (random is! String) {
      throw const AppException('Respons server tidak sesuai.');
    }
    return random;
  }
}
