import 'dart:async';

import '../models/models.dart';

class MockAccount {
  MockAccount({
    required this.uid,
    required this.email,
    required this.password,
    required this.verified,
  });

  final String uid;
  final String email;
  final String password;
  bool verified;
}

/// Basis data palsu di memori. Semua perubahan memanggil [notify] sehingga
/// stream di repository ikut memancarkan data terbaru (mirip snapshots()).
class MockDatabase {
  MockDatabase._();

  static const boxId = 'box-001';
  static const demoResidentId = 'demo-001';
  static const demoAdminId = 'demo-admin';

  final _changes = StreamController<void>.broadcast();

  final Map<String, MockAccount> accounts = {};
  final Map<String, AppUser> users = {};
  final List<ParcelPackage> packages = [];
  final List<AccessLog> logs = [];
  final List<BoxActivity> activities = [];

  String? currentUid;

  /// Durasi PIN penghuni (menit), mirip nilai tersimpan di server.
  int pinValidityMinutes = 30;
  bool boxOnline = true;
  DateTime boxLastSeen = DateTime.now();

  /// Pencatat percobaan membuat PIN / PIN master untuk batas per jam.
  final List<DateTime> pinRequests = [];
  final List<DateTime> masterPinRequests = [];
  final List<DateTime> pinSettingChanges = [];

  void notify() => _changes.add(null);

  /// Stream yang memancarkan hasil [read] sekarang dan setiap ada perubahan.
  Stream<T> watch<T>(T Function() read) {
    late StreamController<T> controller;
    StreamSubscription<void>? sub;
    controller = StreamController<T>(
      onListen: () {
        controller.add(read());
        sub = _changes.stream.listen((_) => controller.add(read()));
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  /// Label seperti dibuat server: "Rina A. · Kamar 01".
  static String makeLabel(String name, String room) {
    final parts = name.trim().split(RegExp(r'\s+'));
    var short = parts.first;
    if (parts.length > 1 && parts[1].isNotEmpty) {
      short = '$short ${parts[1][0].toUpperCase()}.';
    }
    return '$short · Kamar $room';
  }

  factory MockDatabase.seeded() {
    final db = MockDatabase._();
    final now = DateTime.now();

    AppUser user(String id, String name, String room, UserStatus status,
        {UserRole role = UserRole.resident, int daysAgo = 30}) {
      return AppUser(
        id: id,
        name: name,
        room: room,
        label: role == UserRole.admin ? 'Admin' : makeLabel(name, room),
        role: role,
        status: status,
        email: '$id@demo.id',
        createdAt: now.subtract(Duration(days: daysAgo)),
      );
    }

    for (final u in [
      user(demoResidentId, 'Rina Anggraini', '01', UserStatus.active),
      user('demo-002', 'Yoga Aditya', '02', UserStatus.active),
      user('demo-003', 'Dimas Pratama', '05', UserStatus.pending, daysAgo: 1),
      user('demo-005', 'Sari Wulandari', '07', UserStatus.pending, daysAgo: 0),
      user('demo-004', 'Budi Santoso', '09', UserStatus.inactive, daysAgo: 90),
      user(demoAdminId, 'Admin Kos', '-', UserStatus.active,
          role: UserRole.admin),
    ]) {
      db.users[u.id] = u;
      db.accounts[u.id] = MockAccount(
        uid: u.id,
        email: u.email!,
        password: 'demo1234',
        verified: true,
      );
    }

    ParcelPackage pkg(String id, String courier, PackageStatus status,
        Duration ago,
        {String? resi, bool photo = true}) {
      final created = now.subtract(ago);
      return ParcelPackage(
        id: id,
        residentId: demoResidentId,
        courier: courier,
        trackingNumber: resi,
        photoPath: photo ? 'packages/$id.jpg' : null,
        status: status,
        boxId: boxId,
        createdAt: created,
        storedAt: status == PackageStatus.waiting
            ? null
            : created.add(const Duration(minutes: 20)),
        pickedAt: status == PackageStatus.picked
            ? created.add(const Duration(hours: 5))
            : null,
      );
    }

    db.packages.addAll([
      pkg('p1', 'JNE', PackageStatus.stored, const Duration(hours: 2),
          resi: 'JNE0012345678'),
      pkg('p2', 'J&T Express', PackageStatus.waiting,
          const Duration(minutes: 15),
          resi: 'JT5566778899'),
      pkg('p3', 'SiCepat', PackageStatus.picked, const Duration(days: 2),
          resi: 'SCP00998877'),
      pkg('p4', 'Shopee Express', PackageStatus.picked,
          const Duration(days: 6),
          photo: false),
    ]);

    AccessLog log(String id, AccessLogType type, Duration ago,
        {String? userId, num? before, num? after}) {
      return AccessLog(
        id: id,
        boxId: boxId,
        type: type,
        at: now.subtract(ago),
        userId: userId,
        distanceBefore: before,
        distanceAfter: after,
      );
    }

    db.logs.addAll([
      log('l1', AccessLogType.packageIn, const Duration(hours: 2),
          before: 28.5, after: 12.0),
      log('l2', AccessLogType.openUser, const Duration(hours: 1, minutes: 10),
          userId: 'demo-002', before: 12.0, after: 27.8),
      log('l3', AccessLogType.doorClosed,
          const Duration(hours: 1, minutes: 8)),
      log('l4', AccessLogType.failed, const Duration(hours: 5)),
      log('l5', AccessLogType.openUser, const Duration(days: 2),
          userId: demoResidentId, before: 10.5, after: 28.0),
      log('l6', AccessLogType.openMaster, const Duration(days: 3)),
      log('l7', AccessLogType.openUser, const Duration(days: 6),
          userId: demoResidentId),
    ]);

    BoxActivity act(String id, BoxActivityType t, String who, Duration ago) =>
        BoxActivity(
          id: id,
          boxId: boxId,
          type: t,
          actorLabel: who,
          at: now.subtract(ago),
        );

    db.activities.addAll([
      act('a1', BoxActivityType.opened, 'Yoga A. · Kamar 02',
          const Duration(hours: 1, minutes: 10)),
      act('a2', BoxActivityType.opened, 'Rina A. · Kamar 01',
          const Duration(days: 2)),
      act('a3', BoxActivityType.openedAdmin, 'Admin', const Duration(days: 3)),
    ]);

    return db;
  }

  /// Sesi untuk akun yang sedang masuk (dihitung dari data terbaru).
  Session? currentSession() {
    final uid = currentUid;
    if (uid == null) return null;
    final account = accounts[uid];
    if (account == null) return null;
    return Session(
      uid: uid,
      email: account.email,
      emailVerified: account.verified,
      profile: users[uid],
    );
  }
}
