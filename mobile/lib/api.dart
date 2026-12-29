import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

typedef Data = Map<String, dynamic>;

class ApiError implements Exception {
  final String message;
  ApiError(this.message);
  @override
  String toString() => message;
}

class Api {
  Api({http.Client? client, String? url})
    : _client = client ?? http.Client(),
      base =
          url ??
          const String.fromEnvironment(
            'API_URL',
            defaultValue: 'http://10.0.2.2:8080',
          );

  final http.Client _client;
  final String base;
  String? _cookie;
  String? _csrf;
  String? email;
  void Function()? onExpired;

  Future<dynamic> request(String method, String path, [Data? data]) async {
    final req = http.Request(method, Uri.parse('$base/api/v2/$path'))
      ..followRedirects = false;
    if (_cookie != null) req.headers['Cookie'] = _cookie!;
    if (_csrf != null && method != 'GET') req.headers['X-CSRF-TOKEN'] = _csrf!;
    if (data != null) {
      if (path == 'auth/login') {
        req.bodyFields = data.cast<String, String>();
      } else {
        req.headers['Content-Type'] = 'application/json';
        req.body = jsonEncode(data);
      }
    }
    late http.Response res;
    try {
      res = await _client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiError(
        'The server took too long to respond. Refresh before retrying.',
      );
    } on IOException {
      throw ApiError('Cannot reach the farm server. Check your connection.');
    } on http.ClientException {
      throw ApiError('Cannot reach the farm server. Check your connection.');
    }
    final cookie = res.headers['set-cookie']?.split(';').first;
    if (cookie != null && cookie.startsWith('JSESSIONID=')) _cookie = cookie;
    if (res.statusCode == 401 && path == 'auth/login') {
      throw ApiError('Incorrect email or password.');
    }
    final body = utf8.decode(res.bodyBytes);
    final result =
        body.isEmpty || !(res.headers['content-type'] ?? '').contains('json')
        ? null
        : jsonDecode(body);
    final message = result is Map ? result['message'] : null;
    // A rejected CSRF token after timeout may arrive as an empty or JSON 403.
    if (res.statusCode == 401 || (res.statusCode == 403 && message == null)) {
      _clear();
      throw ApiError('Session expired. Please sign in again.');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiError(
        message ?? 'Request failed (${res.statusCode}). Please try again.',
      );
    }
    return result;
  }

  Future<List<Data>> list(String path) async =>
      (await request('GET', path) as List).cast<Data>();
  Future<Data> get(String path) async => await request('GET', path) as Data;

  Future<void> signIn(String address, String password, {String? name}) async {
    _csrf = (await get('auth/csrf'))['token'];
    final credentials = {'email': address.trim(), 'password': password};
    if (name != null) {
      await request('POST', 'auth/register', {
        ...credentials,
        'name': name.trim(),
      });
    }
    await request('POST', 'auth/login', credentials);
    // Spring rotates the session ID and clears its CSRF token on authentication.
    _csrf = (await get('auth/csrf'))['token'];
    email = address.trim();
  }

  Future<void> signOut() async {
    try {
      await request('POST', 'auth/logout');
    } finally {
      _clear();
    }
  }

  void _clear() {
    _cookie = null;
    _csrf = null;
    if (email != null) {
      email = null;
      onExpired?.call();
    }
  }

  void close() => _client.close();
}
