import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_parcel_box_app/core/errors/app_exception.dart';
import 'package:smart_parcel_box_app/data/http/api_client.dart';
import 'package:smart_parcel_box_app/data/http/http_pin_repository.dart';
import 'package:smart_parcel_box_app/data/mock/mock_database.dart';
import 'package:smart_parcel_box_app/data/mock/mock_repositories.dart';
import 'package:smart_parcel_box_app/data/models/models.dart';
import 'package:smart_parcel_box_app/router/app_router.dart';

AsyncValue<Session?> _session({
  bool verified = true,
  AppUser? profile,
}) =>
    AsyncData(Session(uid: 'u', emailVerified: verified, profile: profile));

AppUser _user(UserStatus s, {UserRole role = UserRole.resident}) => AppUser(
      id: 'u',
      name: 'N',
      label: 'N',
      room: '1',
      role: role,
      status: s,
    );

MockClient _client(void Function(http.Request) onRequest, int status, Object body) =>
    MockClient((req) async {
      onRequest(req);
      return http.Response(jsonEncode(body), status,
          headers: {'content-type': 'application/json'});
    });

ApiClient _api(MockClient c) => ApiClient(
    baseUrl: 'http://x/', tokenProvider: () async => 'demo:demo-admin', client: c);

void main() {
  group('HTTP sesuai kontrak', () {
    test('GET /api/pin-settings', () async {
      late http.Request req;
      final repo = HttpPinSettingsRepository(_api(_client(
          (r) => req = r, 200,
          {'ttlMinutes': 30, 'minMinutes': 5, 'maxMinutes': 1440})));
      final s = await repo.getSettings();
      expect((s.ttlMinutes, s.minMinutes, s.maxMinutes), (30, 5, 1440));
      expect(req.method, 'GET');
      expect(req.url.path, '/api/pin-settings');
      expect(req.headers['Authorization'], 'Bearer demo:demo-admin');
    });

    test('PATCH mengirim ttlMinutes sebagai bilangan bulat JSON', () async {
      late http.Request req;
      final repo = HttpPinSettingsRepository(
          _api(_client((r) => req = r, 200, {'ttlMinutes': 120})));
      expect(await repo.setValidityMinutes(120), 120);
      expect(req.method, 'PATCH');
      expect(req.url.path, '/api/admin/pin-settings');
      expect(jsonDecode(req.body), {'ttlMinutes': 120});
    });

    test('galat 400 memakai pesan server', () {
      final repo = HttpPinSettingsRepository(_api(_client((_) {}, 400,
          {'error': 'Durasi PIN harus antara 5 dan 1440 menit.'})));
      expect(
          repo.setValidityMinutes(1),
          throwsA(isA<AppException>().having((e) => e.message, 'pesan',
              'Durasi PIN harus antara 5 dan 1440 menit.')));
    });

    test('resolveUrl: relatif digabung origin tanpa /api tambahan', () {
      final api = ApiClient(
          baseUrl: 'http://10.0.2.2:3000', tokenProvider: () async => 't');
      expect(api.resolveUrl('/api/photos/p1?exp=1&sig=ab'),
          'http://10.0.2.2:3000/api/photos/p1?exp=1&sig=ab');
      expect(api.resolveUrl('https://cdn.x/y.jpg'), 'https://cdn.x/y.jpg');
      // base yang sudah memuat /api tetap menghasilkan origin yang sama
      final withApi = ApiClient(
          baseUrl: 'https://host.example/api/', tokenProvider: () async => 't');
      expect(withApi.resolveUrl('/api/photos/p1'),
          'https://host.example/api/photos/p1');
    });

    test('redeem: durasi dihitung dari expiresAt, 429 ramah', () async {
      final exp = DateTime.now().add(const Duration(hours: 5));
      final ok = HttpPinRepository(_api(_client((_) {}, 201, {
        'pin': '123456',
        'expiresAt': exp.millisecondsSinceEpoch,
        'expiresInSec': 18000,
      })));
      final r = await ok.redeemPin();
      expect(r.validFor.inMinutes, inInclusiveRange(299, 300));

      final limited = HttpPinRepository(_api(_client((_) {}, 429, {})));
      expect(limited.redeemPin(),
          throwsA(isA<AppException>().having((e) => e.statusCode, 'kode', 429)));
    });
  });

  group('redirectFor', () {
    test('memuat → splash', () {
      expect(redirectFor(const AsyncLoading(), '/home'), '/splash');
    });
    test('belum masuk → login', () {
      expect(redirectFor(const AsyncData(null), '/home'), '/login');
      expect(redirectFor(const AsyncData(null), '/register'), isNull);
    });
    test('email belum verifikasi → verify-email', () {
      expect(redirectFor(_session(verified: false), '/login'), '/verify-email');
    });
    test('profil belum ada → complete-profile', () {
      expect(redirectFor(_session(), '/login'), '/complete-profile');
    });
    test('pending/inactive → pending', () {
      expect(redirectFor(_session(profile: _user(UserStatus.pending)), '/home'),
          '/pending');
      expect(
          redirectFor(_session(profile: _user(UserStatus.inactive)), '/home'),
          '/pending');
    });
    test('penghuni aktif tidak boleh ke area admin', () {
      final s = _session(profile: _user(UserStatus.active));
      expect(redirectFor(s, '/admin/box'), '/home');
      expect(redirectFor(s, '/pin'), isNull);
    });
    test('admin diarahkan ke area admin', () {
      final s = _session(
          profile: _user(UserStatus.active, role: UserRole.admin));
      expect(redirectFor(s, '/home'), '/admin/approvals');
      expect(redirectFor(s, '/admin/box'), isNull);
    });
  });

  group('mock', () {
    test('PIN: 6 digit, berlaku 30 menit, batas 6 per jam (429)', () async {
      final db = MockDatabase.seeded();
      await MockAuthRepository(db).signInDemo(MockDatabase.demoResidentId);
      final repo = MockPinRepository(db);
      final r = await repo.redeemPin();
      expect(r.pin, matches(RegExp(r'^\d{6}$')));
      final mins = r.expiresAt.difference(DateTime.now()).inMinutes;
      expect(mins, inInclusiveRange(28, 30));
      for (var i = 0; i < 5; i++) {
        await repo.redeemPin();
      }
      expect(
        repo.redeemPin(),
        throwsA(isA<AppException>().having((e) => e.statusCode, 'kode', 429)),
      );
    });

    test('durasi PIN dapat diatur admin dan dipakai PIN berikutnya', () async {
      final db = MockDatabase.seeded();
      await MockAuthRepository(db).signInDemo(MockDatabase.demoResidentId);
      final settings = MockPinSettingsRepository(db);
      final before = await settings.getSettings();
      expect((before.minMinutes, before.maxMinutes), (5, 1440));
      await settings.setValidityMinutes(10);
      final r = await MockPinRepository(db).redeemPin();
      expect(r.validFor, const Duration(minutes: 10));
      await settings.setValidityMinutes(1440); // maks 1 hari
      expect((await settings.getSettings()).ttlMinutes, 1440);
      expect(settings.setValidityMinutes(4), throwsA(isA<AppException>()));
      expect(settings.setValidityMinutes(1441), throwsA(isA<AppException>()));
    });

    test('PIN ditolak untuk akun pending (403)', () async {
      final db = MockDatabase.seeded();
      db.currentUid = 'demo-003';
      expect(
        MockPinRepository(db).redeemPin(),
        throwsA(isA<AppException>().having((e) => e.statusCode, 'kode', 403)),
      );
    });

    test('persetujuan admin mengubah sesi penghuni secara real-time', () async {
      final db = MockDatabase.seeded();
      final auth = MockAuthRepository(db);
      await auth.signInDemo('demo-003');
      final events = <UserStatus?>[];
      final sub = auth
          .watchSession()
          .listen((s) => events.add(s?.profile?.status));
      await Future<void>.delayed(Duration.zero);
      await MockUserAdminRepository(db)
          .updateUser('demo-003', status: UserStatus.active);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(events, [UserStatus.pending, UserStatus.active]);
    });

    test('updateUser menolak target admin (404)', () {
      final db = MockDatabase.seeded();
      expect(
        MockUserAdminRepository(db)
            .updateUser(MockDatabase.demoAdminId, name: 'X'),
        throwsA(isA<AppException>().having((e) => e.statusCode, 'kode', 404)),
      );
    });

    test('PIN master 8 digit; acak dikembalikan sekali', () async {
      final repo = MockBoxRepository(MockDatabase.seeded());
      expect(await repo.setMasterPin(pin: '12345678'), isNull);
      expect(await repo.setMasterPin(), matches(RegExp(r'^\d{8}$')));
      expect(repo.setMasterPin(pin: '123'), throwsA(isA<AppException>()));
    });

    test('foto: 404 untuk paket tanpa foto', () {
      final repo = MockPackageRepository(MockDatabase.seeded());
      expect(repo.fetchPhotoUrl('p4'), throwsA(isA<AppException>()));
    });
  });
}
