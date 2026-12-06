import '../../core/errors/app_exception.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';

/// POST /api/pins/redeem lewat HTTP (server demo atau server sungguhan).
class HttpPinRepository implements PinRepository {
  HttpPinRepository(this._api);

  final ApiClient _api;

  @override
  Future<PinResult> redeemPin() async {
    final body = await _api.send('POST', '/api/pins/redeem');
    final pin = body['pin'];
    final expiresAt = body['expiresAt'];
    if (pin is! String || expiresAt is! int) {
      throw const AppException('Respons server tidak sesuai.');
    }
    // expiresAt = epoch milidetik. Masa berlaku dihitung dari respons,
    // bukan angka tetap, karena durasi ditentukan server.
    final expires = DateTime.fromMillisecondsSinceEpoch(expiresAt);
    final left = expires.difference(DateTime.now());
    return PinResult(
      pin: pin,
      expiresAt: expires,
      validFor: left > Duration.zero ? left : const Duration(seconds: 1),
    );
  }
}

/// GET /api/pin-settings dan PATCH /api/admin/pin-settings.
class HttpPinSettingsRepository implements PinSettingsRepository {
  HttpPinSettingsRepository(this._api);

  final ApiClient _api;

  @override
  Future<PinSettings> getSettings() async {
    final body = await _api.send('GET', '/api/pin-settings');
    final ttl = body['ttlMinutes'];
    final min = body['minMinutes'];
    final max = body['maxMinutes'];
    if (ttl is! int || min is! int || max is! int) {
      throw const AppException('Respons server tidak sesuai.');
    }
    return PinSettings(ttlMinutes: ttl, minMinutes: min, maxMinutes: max);
  }

  @override
  Future<int> setValidityMinutes(int minutes) async {
    // Server menolak string/desimal: kirim bilangan bulat JSON.
    final body = await _api.send(
      'PATCH',
      '/api/admin/pin-settings',
      body: {'ttlMinutes': minutes},
    );
    final ttl = body['ttlMinutes'];
    if (ttl is! int) {
      throw const AppException('Respons server tidak sesuai.');
    }
    return ttl;
  }
}
