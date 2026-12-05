import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'prefs.dart';

/// Error returned by the GMS API: { success: false, error: { code, message, details } }
class ApiException implements Exception {
  final int status;
  final String code;
  final String message;
  final List<dynamic>? details;
  ApiException(this.status, this.code, this.message, [this.details]);

  /// { 'fullName': 'msg' } from VALIDATION_ERROR details ("body.fullName")
  Map<String, String> get fieldErrors {
    final out = <String, String>{};
    for (final d in details ?? const []) {
      if (d is Map) {
        final f = '${d['field'] ?? ''}'.split('.');
        final key = f.length > 1 ? f.sublist(1).join('.') : f.first;
        out.putIfAbsent(key, () => '${d['message']}');
      }
    }
    return out;
  }

  /// Human message, including validation details
  String get friendly {
    if (code == 'VALIDATION_ERROR' && (details?.isNotEmpty ?? false)) {
      return details!.map((d) => d is Map ? '${d['message']}' : '$d').toSet().join('. ');
    }
    return message;
  }

  @override
  String toString() => friendly;
}

/// Codes that mean "this session is over" -> sign the user out with a reason
const authLostCodes = {
  'SESSION_TIMEOUT', 'SESSION_EXPIRED', 'SESSION_REVOKED', 'ACCOUNT_INACTIVE',
  'INVALID_TOKEN', 'INVALID_REFRESH_TOKEN', 'NO_REFRESH_TOKEN', 'NO_TOKEN',
};

class ApiResult {
  final dynamic data;
  final Map<String, dynamic>? meta;
  ApiResult(this.data, this.meta);
}

/// Talks to the Node API.
/// - access token: memory only
/// - refresh token: secure storage (Keychain / Android Keystore), rotated on every refresh
/// - TOKEN_EXPIRED -> one refresh (shared by concurrent calls) and retry
class Api {
  Api._();
  static final Api I = Api._();

  static const _rtKey = 'gms_refresh_token';
  final _storage = const FlutterSecureStorage();
  final _client = http.Client();

  String? _access;
  Future<Map<String, dynamic>>? _refreshing;

  /// Called when the server ends the session (code, message)
  void Function(String code, String message)? onAuthLost;
  /// Called after every successful refresh with the new auth payload
  void Function(Map<String, dynamic> payload)? onRefreshed;

  String get base => Prefs.I.apiBase;
  String get deviceType {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  Uri uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && '$v' != '') q[k] = '$v';
    });
    final u = Uri.parse('$base/api$path');
    return q.isEmpty ? u : u.replace(queryParameters: q);
  }

  /// Absolute URL for things the API serves (e.g. /api/uploads/x.jpg)
  String absolute(String path) => path.startsWith('http') ? path : '$base$path';

  Map<String, String> _headers({bool json = true}) => {
        if (json) 'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_access != null) 'Authorization': 'Bearer $_access',
      };

  Future<void> setTokens(Map<String, dynamic> payload) async {
    _access = payload['accessToken'] as String?;
    final rt = payload['refreshToken'] as String?;
    if (rt != null) await _storage.write(key: _rtKey, value: rt);
  }

  Future<void> clearTokens() async {
    _access = null;
    await _storage.delete(key: _rtKey);
  }

  Future<bool> hasRefreshToken() async => (await _storage.read(key: _rtKey)) != null;

  ApiException _toError(http.Response r) {
    try {
      final j = jsonDecode(r.body);
      final e = (j is Map ? j['error'] : null) as Map? ?? {};
      var msg = '${e['message'] ?? r.reasonPhrase ?? 'Request failed'}';
      final details = e['details'];
      if (r.statusCode >= 500 && details is Map && details['message'] != null) msg = '$msg: ${details['message']}';
      return ApiException(r.statusCode, '${e['code'] ?? 'HTTP_${r.statusCode}'}', msg, details is List ? details : null);
    } catch (_) {
      if (r.statusCode == 502 || r.statusCode == 504) {
        return ApiException(r.statusCode, 'NETWORK', 'The gym server is not reachable.');
      }
      return ApiException(r.statusCode, 'HTTP_${r.statusCode}', r.reasonPhrase ?? 'Request failed');
    }
  }

  Future<http.Response> _send(String method, Uri u, {Object? body, bool json = true}) async {
    try {
      final req = http.Request(method, u)..headers.addAll(_headers(json: json));
      if (body != null) req.body = jsonEncode(body);
      final streamed = await _client.send(req).timeout(const Duration(seconds: 25));
      return http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException(0, 'NETWORK', 'The gym server took too long to answer. Check the connection.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(0, 'NETWORK', "Can't reach the gym server at $base. Check the server address and your Wi-Fi.");
    }
  }

  /// POST /auth/refresh with the stored refresh token. Concurrent callers share one request.
  Future<Map<String, dynamic>> refresh() {
    return _refreshing ??= () async {
      try {
        final rt = await _storage.read(key: _rtKey);
        if (rt == null) throw ApiException(401, 'NO_REFRESH_TOKEN', 'Please sign in.');
        final r = await _send('POST', uri('/auth/refresh'), body: {'refreshToken': rt});
        if (r.statusCode >= 400) {
          final e = _toError(r);
          if (authLostCodes.contains(e.code) || r.statusCode == 401) await clearTokens();
          throw e;
        }
        final payload = (jsonDecode(r.body) as Map)['data'] as Map<String, dynamic>;
        await setTokens(payload);
        onRefreshed?.call(payload);
        return payload;
      } finally {
        _refreshing = null;
      }
    }();
  }

  Future<ApiResult> request(String method, String path, {Object? body, Map<String, dynamic>? query, bool public = false, bool retried = false}) async {
    final r = await _send(method, uri(path, query), body: body);
    if (r.statusCode >= 400) {
      final e = _toError(r);
      if (e.code == 'TOKEN_EXPIRED' && !retried) {
        try {
          await refresh();
        } on ApiException catch (re) {
          onAuthLost?.call(re.code, re.message);
          rethrow;
        }
        return request(method, path, body: body, query: query, public: public, retried: true);
      }
      if (!public && authLostCodes.contains(e.code)) onAuthLost?.call(e.code, e.message);
      throw e;
    }
    if (r.body.isEmpty) return ApiResult(null, null);
    final j = jsonDecode(r.body);
    return ApiResult(j is Map ? j['data'] : j, j is Map ? (j['meta'] as Map?)?.cast<String, dynamic>() : null);
  }

  Future<ApiResult> get(String path, [Map<String, dynamic>? query]) => request('GET', path, query: query);
  Future<ApiResult> post(String path, [Object? body, bool public = false]) => request('POST', path, body: body ?? {}, public: public);
  Future<ApiResult> put(String path, Object body) => request('PUT', path, body: body);
  Future<ApiResult> patch(String path, [Object? body]) => request('PATCH', path, body: body ?? {});
  Future<ApiResult> delete(String path, [Map<String, dynamic>? query]) => request('DELETE', path, query: query);

  /// Binary download (bill PDF) with the same refresh-and-retry
  Future<Uint8List> download(String path, {bool retried = false}) async {
    final r = await _send('GET', uri(path), json: false);
    if (r.statusCode >= 400) {
      final e = _toError(r);
      if (e.code == 'TOKEN_EXPIRED' && !retried) {
        await refresh();
        return download(path, retried: true);
      }
      throw e;
    }
    return r.bodyBytes;
  }

  /// multipart upload (gym photos)
  Future<ApiResult> upload(String path, {required String field, required Uint8List bytes, required String filename, Map<String, String>? fields, bool retried = false}) async {
    final req = http.MultipartRequest('POST', uri(path))
      ..headers.addAll({'Accept': 'application/json', if (_access != null) 'Authorization': 'Bearer $_access'})
      ..fields.addAll(fields ?? {})
      ..files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename));
    late http.Response r;
    try {
      r = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 60)));
    } catch (_) {
      throw ApiException(0, 'NETWORK', 'Upload failed. Check the connection.');
    }
    if (r.statusCode >= 400) {
      final e = _toError(r);
      if (e.code == 'TOKEN_EXPIRED' && !retried) {
        await refresh();
        return upload(path, field: field, bytes: bytes, filename: filename, fields: fields, retried: true);
      }
      throw e;
    }
    final j = jsonDecode(r.body);
    return ApiResult(j['data'], null);
  }
}

/// shorthand: data as a map / list
extension ApiResultX on ApiResult {
  Map<String, dynamic> get map => (data as Map).cast<String, dynamic>();
  List<Map<String, dynamic>> get list => ((data as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
}
