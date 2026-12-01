import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config/app_config.dart';
import 'secure_token_storage.dart';

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  ApiClient({
    required SecureTokenStorage tokenStorage,
    http.Client? httpClient,
    String? baseUrl,
  })  : _tokenStorage = tokenStorage,
        _http = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final SecureTokenStorage _tokenStorage;
  final http.Client _http;
  final String _baseUrl;

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_baseUrl$normalized').replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers({bool withAuth = true}) async {
    final headers = <String, String>{
      HttpHeaders.acceptHeader: 'application/json',
      HttpHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
    };
    if (withAuth) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    var response = await _http.get(_uri(path, query), headers: await _headers());
    if (response.statusCode == 401 && await _tryRefresh()) {
      response = await _http.get(_uri(path, query), headers: await _headers());
    }
    return _decodeOrThrow(response);
  }

  Future<dynamic> post(
    String path, {
    Object? body,
    bool withAuth = true,
  }) async {
    var response = await _http.post(
      _uri(path),
      headers: await _headers(withAuth: withAuth),
      body: body != null ? jsonEncode(body) : null,
    );
    if (withAuth && response.statusCode == 401 && await _tryRefresh()) {
      response = await _http.post(
        _uri(path),
        headers: await _headers(withAuth: true),
        body: body != null ? jsonEncode(body) : null,
      );
    }
    return _decodeOrThrow(response);
  }

  Future<dynamic> put(String path, {Object? body}) async {
    final response = await _http.put(
      _uri(path),
      headers: await _headers(),
      body: body != null ? jsonEncode(body) : null,
    );
    return _decodeOrThrow(response);
  }

  Future<dynamic> patch(String path, {Object? body}) async {
    final response = await _http.patch(
      _uri(path),
      headers: await _headers(),
      body: body != null ? jsonEncode(body) : null,
    );
    return _decodeOrThrow(response);
  }

  Future<dynamic> delete(String path) async {
    final response = await _http.delete(_uri(path), headers: await _headers());
    return _decodeOrThrow(response);
  }

  Future<dynamic> uploadMultipart(
    String path, {
    required String fileField,
    required String filePath,
    List<String> extraFilePaths = const [],
    String extraField = 'extra_images',
    Map<String, String> fields = const {},
  }) async {
    final request = http.MultipartRequest('POST', _uri(path));
    final token = await _tokenStorage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      request.headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
    }
    request.fields.addAll(fields);
    request.files.add(await http.MultipartFile.fromPath(fileField, filePath));
    for (final extra in extraFilePaths) {
      request.files.add(await http.MultipartFile.fromPath(extraField, extra));
    }
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    return _decodeOrThrow(response);
  }

  Future<bool> _tryRefresh() async {
    final refresh = await _tokenStorage.getRefreshToken();
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final resp = await _http.post(
        _uri('/auth/refresh'),
        headers: await _headers(withAuth: false),
        body: jsonEncode({'refresh_token': refresh}),
      );
      if (resp.statusCode != 200) return false;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final existingUser = await _tokenStorage.getUserJson() ?? '{}';
      await _tokenStorage.saveSession(
        accessToken: data['access_token'] as String,
        refreshToken: (data['refresh_token'] as String?) ?? refresh,
        userJson: existingUser,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  dynamic _decodeOrThrow(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      final contentType = response.headers['content-type'] ?? '';
      if (contentType.contains('text/csv') || contentType.contains('text/plain')) {
        return response.body;
      }
      return jsonDecode(response.body);
    }
    String message = 'Request failed (${response.statusCode})';
    try {
      final parsed = jsonDecode(response.body);
      if (parsed is Map && parsed['detail'] != null) {
        message = parsed['detail'].toString();
      }
    } catch (_) {}
    throw ApiException(response.statusCode, message);
  }
}
