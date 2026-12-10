import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Where the session token and the last known profile are kept between launches.
/// The app uses the Android Keystore / iOS Keychain (secure_session_store.dart); tests use memory.
abstract class SessionStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class MemorySessionStore implements SessionStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// The server answered with an error. [message] is written for the student.
class ApiException implements Exception {
  const ApiException(this.status, this.message, [this.code]);
  final int status;
  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// The server couldn't be reached (no internet, timeout).
class NetworkException implements Exception {
  const NetworkException();
  static const text = 'No internet connection. Check your connection and try again.';

  @override
  String toString() => text;
}

/// JSON over HTTP with the Better Auth session token (see neetora-web/docs/app-api.md).
/// The token arrives in the `set-auth-token` response header after sign-in and is sent back
/// as `Authorization: Bearer <token>`.
class ApiClient {
  ApiClient({required this.baseUrl, required this.store, http.Client? client}) : _http = client ?? http.Client();

  final String baseUrl;
  final SessionStore store;
  final http.Client _http;

  static const _tokenKey = 'neetora_session_token';
  static const _timeout = Duration(seconds: 30);

  String? _token;
  bool _loaded = false;

  Future<String?> token() async {
    if (!_loaded) {
      _token = await store.read(_tokenKey);
      _loaded = true;
    }
    return _token;
  }

  Future<void> setToken(String? value) async {
    _token = value;
    _loaded = true;
    if (value == null) {
      await store.delete(_tokenKey);
    } else {
      await store.write(_tokenKey, value);
    }
  }

  Uri _uri(String path, [Map<String, String?>? query]) {
    final q = {
      for (final e in (query ?? const <String, String?>{}).entries)
        if (e.value != null) e.key: e.value!,
    };
    return Uri.parse('$baseUrl$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<Map<String, String>> _headers({bool json = false}) async {
    final t = await token();
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (t != null) 'Authorization': 'Bearer $t',
    };
  }

  /// Sends a request and returns the decoded JSON body (a Map, a List or null).
  /// [path] starts with "/api/...". Throws [ApiException] or [NetworkException].
  Future<dynamic> send(
    String method,
    String path, {
    Object? body,
    Map<String, String?>? query,
    Duration timeout = _timeout,
    void Function(double progress)? onProgress,
  }) async {
    final request = http.Request(method, _uri(path, query))..headers.addAll(await _headers(json: body != null));
    if (body != null) request.body = jsonEncode(body);
    return _run(request, timeout: timeout, onProgress: onProgress);
  }

  /// A multipart form with text [fields] and JPG/PNG [files] sent under [fileField].
  Future<dynamic> sendForm(String path, {required Map<String, String> fields, String fileField = 'images', List<Uint8List> files = const []}) async {
    final request = http.MultipartRequest('POST', _uri(path))
      ..headers.addAll(await _headers())
      ..fields.addAll(fields);
    for (final (i, bytes) in files.indexed) {
      request.files.add(http.MultipartFile.fromBytes(fileField, bytes, filename: 'photo-${i + 1}.jpg'));
    }
    return _run(request, timeout: const Duration(seconds: 90));
  }

  Future<dynamic> _run(http.BaseRequest request, {required Duration timeout, void Function(double progress)? onProgress}) async {
    final int status;
    final String text;
    try {
      final response = await _http.send(request).timeout(timeout);
      final fresh = response.headers['set-auth-token'];
      if (fresh != null && fresh.isNotEmpty) await setToken(Uri.decodeComponent(fresh));

      // Read in parts so a large download (a mock paper with its figures) can show progress.
      final total = response.contentLength ?? 0;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(timeout)) {
        bytes.add(chunk);
        if (onProgress == null) continue;
        // Compressed answers don't say how long they are: then the bar creeps towards full
        // as data arrives instead of standing still.
        onProgress(total > 0 ? (bytes.length / total).clamp(0, 1).toDouble() : 1 - 1 / (1 + bytes.length / 150000));
      }
      status = response.statusCode;
      text = utf8.decode(bytes.takeBytes(), allowMalformed: true);
    } on SocketException {
      throw const NetworkException();
    } on TimeoutException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    } on HandshakeException {
      throw const NetworkException();
    }

    dynamic data;
    try {
      data = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      data = null;
    }
    if (status >= 200 && status < 300) return data;

    // The app API answers { error, code? }; Better Auth answers { message, code }.
    String? message;
    String? code;
    if (data is Map) {
      message = (data['error'] ?? data['message']) as String?;
      code = data['code'] as String?;
    }
    throw ApiException(status, message == null || message.isEmpty ? 'Something went wrong. Please try again.' : message, code);
  }
}
