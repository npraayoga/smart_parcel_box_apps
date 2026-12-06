import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../router/app_router.dart';

/// Kunci untuk menampilkan SnackBar dari luar pohon widget layar.
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Menyinkronkan token FCM dengan sesi dan menangani pesan masuk.
/// Tidak melakukan apa-apa pada mode mock (fcmServiceProvider = null).
///
/// - Token didaftarkan setelah akun `active`, dihapus saat keluar
///   (di FirebaseAuthRepository.signOut).
/// - Pesan saat aplikasi terbuka → SnackBar. Saat di latar belakang, sistem
///   menampilkan notifikasi sendiri; mengetuknya membuka layar terkait.
final notificationSyncProvider = Provider<void>((ref) {
  final fcm = ref.watch(fcmServiceProvider);
  if (fcm == null) return;

  // Layar tujuan menurut peran dan isi pesan.
  void open(RemoteMessage msg) {
    final isAdmin = ref.read(currentUserProvider)?.isAdmin ?? false;
    final router = ref.read(routerProvider);
    if (isAdmin) {
      router.go('/admin/box');
    } else if (msg.data.containsKey('packageId')) {
      router.go('/packages');
    } else if (msg.data.containsKey('boxId')) {
      router.go('/activity');
    }
  }

  String? registeredUid;
  var initialHandled = false;
  ref.listen(sessionProvider, (_, next) {
    final profile = next.value?.profile;
    final uid = (profile != null && profile.isActive) ? next.value!.uid : null;
    if (uid != null && uid != registeredUid) {
      registeredUid = uid;
      // Gagal mendaftar token tidak boleh mengganggu aplikasi.
      fcm.register(uid).catchError((Object _) {});
      // Cold start: aplikasi dibuka dengan mengetuk notifikasi. Ditangani
      // sekali, setelah akun aktif agar tidak terpental oleh redirect.
      if (!initialHandled) {
        initialHandled = true;
        fcm.initialMessage().then((msg) {
          if (msg != null) open(msg);
        }).catchError((Object _) {});
      }
    } else if (uid == null) {
      registeredUid = null;
    }
  }, fireImmediately: true);

  final foreground = fcm.foregroundMessages.listen((msg) {
    final n = msg.notification;
    if (n == null) return;
    final text = [n.title, n.body].whereType<String>().join('\n');
    rootMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  });

  final opened = fcm.openedMessages.listen(open);

  ref.onDispose(() {
    foreground.cancel();
    opened.cancel();
  });
});
