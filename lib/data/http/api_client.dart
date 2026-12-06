import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/errors/app_exception.dart';

/// Klien HTTP tipis untuk server (docs/api.md): menambah header Bearer, batas
/// waktu, dan menerjemahkan galat menjadi [AppException] berpesan ramah.
/// Dipakai server demo (token `demo:<id>`) maupun server sungguhan (ID token).
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokenProvider,
    http.Client? client,
  })  : baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _client = client ?? http.Client();

  final String baseUrl;
  final Future<String> Function() tokenProvider;
  final http.Client _client;

  /// Mengubah URL dari server menjadi URL lengkap. URL relatif (diawali `/`,
  /// mis. `/api/photos/<id>?exp=..&sig=..`) digabung dengan ORIGIN server
  /// (skema+host+port) tanpa `/api` tambahan karena sudah ada di URL itu.
  /// URL absolut (http/https, mode demo) dipakai apa adanya.
  String resolveUrl(String url) {
    if (!url.startsWith('/')) return url;
    final base = Uri.parse(baseUrl);
    final port = base.hasPort ? ':${base.port}' : '';
    return '${base.scheme}://${base.host}$port$url';
  }

  static const _timeout = Duration(seconds: 10);
  static const _unreachable =
      'Tidak dapat terhubung ke server. Periksa koneksi atau alamat server.';

  /// Mengembalikan isi JSON untuk respons 2xx; selain itu melempar [AppException].
  Future<Map<String, dynamic>> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await tokenProvider();
    final headers = {
      'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };
    final uri = Uri.parse('$baseUrl$path');
    final encoded = body == null ? null : jsonEncode(body);

    final http.Response res;
    try {
      res = await (switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'PATCH' => _client.patch(uri, headers: headers, body: encoded),
        _ => _client.post(uri, headers: headers, body: encoded),
      })
          .timeout(_timeout);
    } on TimeoutException {
      throw const AppException('Server tidak merespons. Coba lagi.');
    } on SocketException {
      throw const AppException(_unreachable);
    } on http.ClientException {
      throw const AppException(_unreachable);
    } on FormatException {
      throw const AppException('Alamat server tidak valid.');
    }

    Map<String, dynamic> json = const {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {
      // Abaikan; ditangani lewat kode status.
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return json;

    // Pesan galat server berbahasa Indonesia; dipakai apa adanya bila ada.
    final serverMessage = json['error'] is String ? json['error'] as String : null;
    final code = res.statusCode;
    throw switch (code) {
      401 => const AppException('Sesi berakhir. Silakan masuk lagi.',
          statusCode: 401),
      403 => AppException(serverMessage ?? 'Akses ditolak.', statusCode: 403),
      429 => AppException(
          serverMessage ?? 'Terlalu sering. Coba lagi dalam beberapa saat.',
          statusCode: 429),
      400 => AppException(serverMessage ?? 'Permintaan tidak valid.',
          statusCode: 400),
      404 => AppException(serverMessage ?? 'Data tidak ditemukan.',
          statusCode: 404),
      _ => AppException('Gagal memproses permintaan (kode $code).',
          statusCode: code),
    };
  }
}
