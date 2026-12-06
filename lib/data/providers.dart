import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/config/dev_settings.dart';
import 'firebase/fcm_service.dart';
import 'firebase/firebase_auth_repository.dart';
import 'firebase/firebase_repositories.dart';
import 'http/api_client.dart';
import 'http/http_pin_repository.dart';
import 'mock/mock_database.dart';
import 'mock/mock_repositories.dart';
import 'models/models.dart';
import 'repositories/repositories.dart';

/// Satu-satunya tempat yang memilih implementasi Mock atau Firebase
/// (berdasarkan AppConfig.dataSource). Layar hanya memakai provider di bawah.
final mockDatabaseProvider = Provider<MockDatabase>((ref) {
  return MockDatabase.seeded();
});

// ---- Firebase (hanya dibuat bila DATA_SOURCE=firebase) ----

final fcmServiceProvider = Provider<FcmService?>((ref) {
  if (AppConfig.dataSource != DataSource.firebase) return null;
  return FcmService(FirebaseMessaging.instance, FirebaseFirestore.instance);
});

/// Klien untuk server sungguhan memakai Firebase ID token.
final _serverApiProvider = Provider<ApiClient>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return ApiClient(baseUrl: AppConfig.apiBase, tokenProvider: auth.getIdToken);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return switch (AppConfig.dataSource) {
    DataSource.mock => MockAuthRepository(ref.watch(mockDatabaseProvider)),
    DataSource.firebase => FirebaseAuthRepository(
        auth: FirebaseAuth.instance,
        firestore: FirebaseFirestore.instance,
        apiBase: AppConfig.apiBase,
        fcm: ref.watch(fcmServiceProvider),
      ),
  };
});

final packageRepositoryProvider = Provider<PackageRepository>((ref) {
  return switch (AppConfig.dataSource) {
    DataSource.mock => MockPackageRepository(ref.watch(mockDatabaseProvider)),
    DataSource.firebase => FirebasePackageRepository(
        FirebaseFirestore.instance, ref.watch(_serverApiProvider)),
  };
});

/// Klien server bila PIN/pengaturannya harus lewat HTTP (server demo atau
/// server sungguhan); null bila memakai data mock lokal.
ApiClient? _apiClient(Ref ref) {
  switch (AppConfig.dataSource) {
    case DataSource.mock:
      final dev = ref.watch(devSettingsProvider);
      if (dev.pinSource != PinSource.demoServer) return null;
      // Server demo: token mock berbentuk "demo:<id penghuni>".
      final auth = ref.watch(authRepositoryProvider);
      return ApiClient(baseUrl: dev.apiBase, tokenProvider: auth.getIdToken);
    case DataSource.firebase:
      return ref.watch(_serverApiProvider);
  }
}

final pinRepositoryProvider = Provider<PinRepository>((ref) {
  final api = _apiClient(ref);
  return api == null
      ? MockPinRepository(ref.watch(mockDatabaseProvider))
      : HttpPinRepository(api);
});

final pinSettingsRepositoryProvider = Provider<PinSettingsRepository>((ref) {
  final api = _apiClient(ref);
  return api == null
      ? MockPinSettingsRepository(ref.watch(mockDatabaseProvider))
      : HttpPinSettingsRepository(api);
});

final accessLogRepositoryProvider = Provider<AccessLogRepository>((ref) {
  return switch (AppConfig.dataSource) {
    DataSource.mock => MockAccessLogRepository(ref.watch(mockDatabaseProvider)),
    DataSource.firebase =>
      FirebaseAccessLogRepository(FirebaseFirestore.instance),
  };
});

final boxActivityRepositoryProvider = Provider<BoxActivityRepository>((ref) {
  return switch (AppConfig.dataSource) {
    DataSource.mock =>
      MockBoxActivityRepository(ref.watch(mockDatabaseProvider)),
    DataSource.firebase =>
      FirebaseBoxActivityRepository(FirebaseFirestore.instance),
  };
});

final userAdminRepositoryProvider = Provider<UserAdminRepository>((ref) {
  return switch (AppConfig.dataSource) {
    DataSource.mock => MockUserAdminRepository(ref.watch(mockDatabaseProvider)),
    DataSource.firebase => FirebaseUserAdminRepository(
        FirebaseFirestore.instance, ref.watch(_serverApiProvider)),
  };
});

final boxRepositoryProvider = Provider<BoxRepository>((ref) {
  return switch (AppConfig.dataSource) {
    DataSource.mock => MockBoxRepository(ref.watch(mockDatabaseProvider)),
    DataSource.firebase => FirebaseBoxRepository(
        FirebaseFirestore.instance, ref.watch(_serverApiProvider)),
  };
});

// ---- Data turunan yang dipakai layar ----

final sessionProvider = StreamProvider<Session?>((ref) {
  return ref.watch(authRepositoryProvider).watchSession();
});

/// Profil pengguna yang sedang masuk (null bila belum ada).
final currentUserProvider = Provider<AppUser?>((ref) {
  return ref.watch(sessionProvider).value?.profile;
});

final myPackagesProvider = StreamProvider.autoDispose<List<ParcelPackage>>((ref) {
  final uid = ref.watch(currentUserProvider.select((u) => u?.id));
  if (uid == null) return const Stream.empty();
  return ref.watch(packageRepositoryProvider).watchMyPackages(uid);
});

final myLogsProvider = StreamProvider.autoDispose<List<AccessLog>>((ref) {
  final uid = ref.watch(currentUserProvider.select((u) => u?.id));
  if (uid == null) return const Stream.empty();
  return ref.watch(accessLogRepositoryProvider).watchMyLogs(uid);
});

final allLogsProvider = StreamProvider.autoDispose<List<AccessLog>>((ref) {
  return ref.watch(accessLogRepositoryProvider).watchAllLogs();
});

final boxActivityProvider = StreamProvider.autoDispose<List<BoxActivity>>((ref) {
  return ref.watch(boxActivityRepositoryProvider).watchRecent();
});

final residentsProvider = StreamProvider.autoDispose<List<AppUser>>((ref) {
  return ref.watch(userAdminRepositoryProvider).watchResidents();
});

/// Durasi PIN + batas dari server. Dibaca sekali saat layar dibuka; panggil
/// `ref.invalidate` setelah menyimpan. Tanpa retry otomatis agar galat langsung tampil.
final pinSettingsProvider = FutureProvider.autoDispose<PinSettings>(
  (ref) => ref.watch(pinSettingsRepositoryProvider).getSettings(),
  retry: (_, _) => null,
);

final boxStatusProvider = StreamProvider.autoDispose<BoxStatus>((ref) {
  return ref.watch(boxRepositoryProvider).watchStatus();
});
