import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/errors/app_exception.dart';
import '../http/api_client.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'fcm_service.dart';
import 'firestore_mappers.dart';

/// Autentikasi Email/Password + profil `users/{uid}` (dibaca real-time).
/// Profil dibuat server lewat POST /api/users/register; klien tidak menulisnya.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required FirebaseAuth auth,
    required FirebaseFirestore firestore,
    required String apiBase,
    FcmService? fcm,
  })  : _auth = auth,
        _fs = firestore,
        _fcm = fcm {
    _api = ApiClient(baseUrl: apiBase, tokenProvider: getIdToken);
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _fs;
  final FcmService? _fcm;
  late final ApiClient _api;

  /// Memaksa pembangunan ulang sesi (mis. setelah reload status verifikasi).
  final _tick = StreamController<void>.broadcast();
  AppUser? _lastProfile;

  @override
  List<DemoAccount> get demoAccounts => const [];

  @override
  Future<void> signInDemo(String demoId) async =>
      throw const AppException('Akun contoh tidak tersedia.');

  @override
  Session? get currentSession {
    final user = _auth.currentUser;
    if (user == null) return null;
    return Session(
      uid: user.uid,
      email: user.email,
      emailVerified: user.emailVerified,
      profile: _lastProfile,
    );
  }

  @override
  Stream<Session?> watchSession() {
    late StreamController<Session?> out;
    StreamSubscription<User?>? userSub;
    StreamSubscription<void>? tickSub;
    StreamSubscription<AppUser?>? profileSub;
    String? lastKey;

    void rebuild({bool force = false}) {
      final user = _auth.currentUser;
      final key = user == null ? 'out' : '${user.uid}:${user.emailVerified}';
      // userChanges() juga memancar saat token diperbarui; abaikan bila
      // yang berubah bukan akun/status verifikasi.
      if (!force && key == lastKey) return;
      lastKey = key;

      profileSub?.cancel();
      profileSub = null;

      if (user == null) {
        _lastProfile = null;
        out.add(null);
        return;
      }
      Session build(AppUser? profile) => Session(
            uid: user.uid,
            email: user.email,
            emailVerified: user.emailVerified,
            profile: profile,
          );
      if (!user.emailVerified) {
        _lastProfile = null;
        out.add(build(null));
        return;
      }
      profileSub = _fs
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .map((s) => s.exists ? userFromDoc(s) : null)
          .listen((profile) {
        _lastProfile = profile;
        out.add(build(profile));
      }, onError: out.addError);
    }

    out = StreamController<Session?>(
      onListen: () {
        userSub = _auth.userChanges().listen((_) => rebuild(),
            onError: out.addError);
        tickSub = _tick.stream.listen((_) => rebuild(force: true));
      },
      onCancel: () async {
        await userSub?.cancel();
        await tickSub?.cancel();
        await profileSub?.cancel();
      },
    );
    return out.stream;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    }
  }

  static String _authMessage(FirebaseAuthException e) => switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' =>
          'Email atau kata sandi salah.',
        'invalid-email' => 'Format email tidak valid.',
        'user-disabled' => 'Akun ini dinonaktifkan.',
        'email-already-in-use' => 'Email sudah terdaftar.',
        'weak-password' => 'Kata sandi terlalu lemah (minimal 6 karakter).',
        'too-many-requests' =>
          'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.',
        'network-request-failed' =>
          'Tidak ada koneksi internet. Periksa jaringan Anda.',
        _ => 'Terjadi kesalahan autentikasi. Silakan coba lagi.',
      };

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() => _auth.signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          ));

  @override
  Future<void> signUp({required String email, required String password}) =>
      _guard(() => _auth.createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          ));

  @override
  Future<void> sendEmailVerification() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) {
          throw const AppException('Sesi berakhir. Silakan masuk lagi.',
              statusCode: 401);
        }
        await user.sendEmailVerification();
      });

  @override
  Future<void> reload() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) return;
        await user.reload();
        // Segarkan token agar klaim email_verified ikut diperbarui; server
        // menolak pendaftaran bila token lama masih belum terverifikasi.
        await _auth.currentUser?.getIdToken(true);
        _tick.add(null);
      });

  @override
  Future<void> registerProfile({
    required String name,
    required String room,
  }) async {
    // 201 = profil baru, 200 = sudah ada (aman dipanggil ulang).
    await _api.send('POST', '/api/users/register',
        body: {'name': name.trim(), 'room': room.trim()});
    // Profil muncul lewat snapshots() pada watchSession.
  }

  @override
  Future<String> getIdToken() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Silakan masuk terlebih dahulu.',
          statusCode: 401);
    }
    final token = await user.getIdToken();
    if (token == null) {
      throw const AppException('Sesi berakhir. Silakan masuk lagi.',
          statusCode: 401);
    }
    return token;
  }

  @override
  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      try {
        await _fcm?.unregister(uid);
      } catch (_) {
        // Gagal menghapus token tidak boleh menghalangi keluar.
      }
    }
    await _auth.signOut();
  }
}
