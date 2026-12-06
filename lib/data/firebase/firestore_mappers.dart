import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

/// Pemetaan dokumen Firestore → model (docs/firestore-schema.md).
/// Field waktu bertipe Timestamp → `.toDate()`. Nilai tak dikenal dibaca
/// dengan aman agar satu dokumen aneh tidak menjatuhkan seluruh daftar.

DateTime? tsOrNull(Object? v) => v is Timestamp ? v.toDate() : null;

AppUser userFromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
  final m = d.data() ?? const <String, dynamic>{};
  return AppUser(
    id: d.id,
    name: (m['name'] as String?) ?? '',
    label: (m['label'] as String?) ?? (m['name'] as String?) ?? '',
    room: (m['room'] as String?) ?? '',
    role: m['role'] == 'admin' ? UserRole.admin : UserRole.resident,
    // Status tak dikenal diperlakukan sebagai tidak aktif (paling aman).
    status: switch (m['status']) {
      'active' => UserStatus.active,
      'pending' => UserStatus.pending,
      _ => UserStatus.inactive,
    },
    email: m['email'] as String?,
    createdAt: tsOrNull(m['createdAt']),
  );
}

ParcelPackage packageFromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
  final m = d.data() ?? const <String, dynamic>{};
  return ParcelPackage(
    id: d.id,
    residentId: m['residentId'] as String?,
    courier: (m['courier'] as String?) ?? '-',
    trackingNumber: m['trackingNumber'] as String?,
    // Dokumen hanya menyimpan photoPath; URL diambil lewat server.
    photoPath: m['photoPath'] as String?,
    status: switch (m['status']) {
      'stored' => PackageStatus.stored,
      'picked' => PackageStatus.picked,
      _ => PackageStatus.waiting,
    },
    boxId: (m['boxId'] as String?) ?? '',
    // createdAt bisa null sesaat bila server timestamp belum terselesaikan.
    createdAt: tsOrNull(m['createdAt']) ?? DateTime.now(),
    storedAt: tsOrNull(m['storedAt']),
    pickedAt: tsOrNull(m['pickedAt']),
  );
}

AccessLog accessLogFromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
  final m = d.data() ?? const <String, dynamic>{};
  return AccessLog(
    id: d.id,
    boxId: (m['boxId'] as String?) ?? '',
    userId: m['userId'] as String?,
    type: switch (m['type']) {
      'open_user' => AccessLogType.openUser,
      'open_master' => AccessLogType.openMaster,
      'door_closed' => AccessLogType.doorClosed,
      'package_in' => AccessLogType.packageIn,
      _ => AccessLogType.failed,
    },
    at: tsOrNull(m['at']) ?? DateTime.now(),
    distanceBefore: m['distanceBefore'] as num?,
    distanceAfter: m['distanceAfter'] as num?,
  );
}

BoxActivity boxActivityFromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
  final m = d.data() ?? const <String, dynamic>{};
  return BoxActivity(
    id: d.id,
    boxId: (m['boxId'] as String?) ?? '',
    type: m['type'] == 'opened_admin'
        ? BoxActivityType.openedAdmin
        : BoxActivityType.opened,
    actorLabel: (m['actorLabel'] as String?) ?? 'Seseorang',
    at: tsOrNull(m['at']) ?? DateTime.now(),
  );
}
