import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

// Kontrak backend (flutter-guide.md §5) memakai FirebaseMessaging.getToken().
// Di firebase_messaging 17 API itu ditandai deprecated (diganti register()/
// onRegistered yang memberi Installation ID, bukan token FCM). Kita tetap
// mengikuti kontrak sampai backend menyatakan mendukung ID baru itu.
// ignore_for_file: deprecated_member_use

/// Token notifikasi (FCM) disimpan ke profil sendiri. Satu-satunya field yang
/// boleh ditulis klien adalah `fcmTokens` (lihat firestore.rules).
class FcmService {
  FcmService(this._messaging, this._firestore);

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  StreamSubscription<String>? _refreshSub;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _firestore.collection('users').doc(uid);

  /// Pesan yang tiba saat aplikasi sedang terbuka.
  Stream<RemoteMessage> get foregroundMessages => FirebaseMessaging.onMessage;

  /// Pengguna mengetuk notifikasi saat aplikasi di latar belakang.
  Stream<RemoteMessage> get openedMessages => FirebaseMessaging.onMessageOpenedApp;

  /// Pesan yang membuka aplikasi dari kondisi mati total (hanya sekali).
  Future<RemoteMessage?> initialMessage() => _messaging.getInitialMessage();

  Future<void> register(String uid) async {
    // Android 13+ butuh izin POST_NOTIFICATIONS.
    final settings = await _messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    final token = await _messaging.getToken();
    if (token == null) return;
    await _add(uid, token);
    await _refreshSub?.cancel();
    _refreshSub = _messaging.onTokenRefresh.listen((t) => _add(uid, t));
  }

  /// Dipanggil sebelum keluar (selagi masih login) agar notifikasi tidak
  /// terkirim ke perangkat ini lagi.
  Future<void> unregister(String uid) async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    final token = await _messaging.getToken();
    if (token == null) return;
    await _user(uid).update({
      'fcmTokens': FieldValue.arrayRemove([token]),
    });
  }

  Future<void> _add(String uid, String token) => _user(uid).update({
        'fcmTokens': FieldValue.arrayUnion([token]),
      });
}
