/// Model data sesuai docs/firestore-schema.md dan docs/api.md.
/// Waktu Firestore (Timestamp) sudah dikonversi ke DateTime lewat `.toDate()`.
library;

enum UserRole { resident, admin }

enum UserStatus { pending, active, inactive }

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.label,
    required this.room,
    required this.role,
    required this.status,
    this.email,
    this.createdAt,
  });

  final String id;
  final String name;

  /// Label tampil, mis. "Rina A. · Kamar 01".
  final String label;
  final String room;
  final UserRole role;
  final UserStatus status;
  final String? email;
  final DateTime? createdAt;

  bool get isAdmin => role == UserRole.admin;
  bool get isActive => status == UserStatus.active;

  AppUser copyWith({
    String? name,
    String? label,
    String? room,
    UserStatus? status,
  }) =>
      AppUser(
        id: id,
        name: name ?? this.name,
        label: label ?? this.label,
        room: room ?? this.room,
        role: role,
        status: status ?? this.status,
        email: email,
        createdAt: createdAt,
      );
}

/// Keadaan sesi login: akun Auth + profil (profil bisa belum ada).
class Session {
  const Session({
    required this.uid,
    required this.emailVerified,
    this.email,
    this.profile,
  });

  final String uid;
  final String? email;
  final bool emailVerified;
  final AppUser? profile;
}

enum PackageStatus { waiting, stored, picked }

class ParcelPackage {
  const ParcelPackage({
    required this.id,
    required this.courier,
    required this.status,
    required this.boxId,
    required this.createdAt,
    this.residentId,
    this.trackingNumber,
    this.photoPath,
    this.storedAt,
    this.pickedAt,
  });

  final String id;
  final String? residentId;
  final String courier;
  final String? trackingNumber;
  final String? photoPath;
  final PackageStatus status;
  final String boxId;
  final DateTime createdAt;
  final DateTime? storedAt;
  final DateTime? pickedAt;

  /// Dokumen hanya menyimpan photoPath; URL diambil lewat server.
  bool get hasPhoto => photoPath != null;
}

enum AccessLogType { openUser, openMaster, failed, doorClosed, packageIn }

class AccessLog {
  const AccessLog({
    required this.id,
    required this.boxId,
    required this.type,
    required this.at,
    this.userId,
    this.distanceBefore,
    this.distanceAfter,
  });

  final String id;
  final String boxId;

  /// Hanya terisi untuk open_user.
  final String? userId;
  final AccessLogType type;
  final DateTime at;

  /// Bacaan sensor HC-SR04 (cm), bisa null. Hanya ditampilkan ke admin.
  final num? distanceBefore;
  final num? distanceAfter;
}

enum BoxActivityType { opened, openedAdmin }

/// Koleksi boxActivity (hanya baca): hanya label pembuka yang terlihat.
class BoxActivity {
  const BoxActivity({
    required this.id,
    required this.boxId,
    required this.type,
    required this.actorLabel,
    required this.at,
  });

  final String id;
  final String boxId;
  final BoxActivityType type;
  final String actorLabel;
  final DateTime at;
}

class BoxStatus {
  const BoxStatus({required this.boxId, required this.online, this.lastSeen});

  final String boxId;
  final bool online;
  final DateTime? lastSeen;
}

/// Hasil GET /api/pin-settings: durasi PIN yang berlaku dan batas dari server.
class PinSettings {
  const PinSettings({
    required this.ttlMinutes,
    required this.minMinutes,
    required this.maxMinutes,
  });

  final int ttlMinutes;
  final int minMinutes;
  final int maxMinutes;
}

/// Hasil POST /api/pins/redeem. Jangan disimpan di penyimpanan lokal.
class PinResult {
  const PinResult({
    required this.pin,
    required this.expiresAt,
    required this.validFor,
  });

  final String pin;
  final DateTime expiresAt;

  /// Total masa berlaku PIN ini (dari server), untuk progress hitung mundur.
  final Duration validFor;
}
