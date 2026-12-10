import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'offline_session.dart';

/// Where offline attempts are kept. Production: one AES-256-GCM encrypted file per attempt in
/// the app's private storage, with the key in the Android Keystore (via flutter_secure_storage),
/// so neither the paper nor the answers can be read or edited outside the app. Tests use memory.
abstract class StoreBackend {
  Future<String?> read(String name);
  Future<void> write(String name, String contents);
  Future<List<String>> names();
}

class ExamStore {
  ExamStore([StoreBackend? backend]) : _backend = backend ?? EncryptedFileBackend();

  final StoreBackend _backend;

  static String _name(String attemptId) => 'attempt-$attemptId';

  Future<void> save(OfflineSession s) => _backend.write(_name(s.attemptId), jsonEncode(s.toJson()));

  Future<OfflineSession?> load(String attemptId) async {
    final raw = await _backend.read(_name(attemptId));
    return raw == null ? null : OfflineSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  /// The paper's figures, kept apart from the answers so saving an answer stays quick.
  Future<void> saveFigures(String attemptId, Map<String, Uint8List> images) =>
      _backend.write('figures-$attemptId', jsonEncode({for (final e in images.entries) e.key: base64Encode(e.value)}));

  Future<Map<String, Uint8List>> loadFigures(String attemptId) async {
    final raw = await _backend.read('figures-$attemptId');
    if (raw == null) return const {};
    return {for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) e.key: base64Decode(e.value as String)};
  }

  Future<List<OfflineSession>> all() async {
    final out = <OfflineSession>[];
    for (final n in await _backend.names()) {
      if (!n.startsWith('attempt-')) continue;
      final s = await load(n.substring('attempt-'.length));
      if (s != null) out.add(s);
    }
    return out;
  }

  /// The attempt this phone holds for a mock that hasn't reached the server yet, if any.
  Future<OfflineSession?> openFor(String testId) async {
    final list = (await all()).where((s) => s.testId == testId && !s.uploaded).toList();
    return list.isEmpty ? null : list.first;
  }

  /// Submitted attempts still to be sent to the server.
  Future<List<OfflineSession>> pendingUploads() async => (await all()).where((s) => s.submitted && !s.uploaded).toList();
}

/// AES-256-GCM files. Each write goes to a temporary file first and then replaces the old one,
/// so a crash or a flat battery mid-write never leaves a half-written attempt.
class EncryptedFileBackend implements StoreBackend {
  static const _keyName = 'neetora_exam_store_key';
  final _aes = AesGcm.with256bits();
  final _secure = const FlutterSecureStorage();
  SecretKey? _key;
  Directory? _dir;

  Future<SecretKey> _secretKey() async {
    if (_key != null) return _key!;
    var b64 = await _secure.read(key: _keyName);
    if (b64 == null) {
      final r = Random.secure();
      b64 = base64Encode(List<int>.generate(32, (_) => r.nextInt(256)));
      await _secure.write(key: _keyName, value: b64);
    }
    return _key = SecretKey(base64Decode(b64));
  }

  Future<Directory> _folder() async {
    if (_dir != null) return _dir!;
    final d = Directory('${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}exams');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<File> _file(String name) async => File('${(await _folder()).path}${Platform.pathSeparator}$name.bin');

  @override
  Future<String?> read(String name) async {
    final f = await _file(name);
    if (!await f.exists()) return null;
    final box = SecretBox.fromConcatenation(await f.readAsBytes(), nonceLength: 12, macLength: 16);
    // Throws if the file was edited: GCM checks it hasn't been tampered with.
    final clear = await _aes.decrypt(box, secretKey: await _secretKey());
    return utf8.decode(clear);
  }

  @override
  Future<void> write(String name, String contents) async {
    final box = await _aes.encrypt(utf8.encode(contents), secretKey: await _secretKey());
    final f = await _file(name);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(box.concatenation(), flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<List<String>> names() async {
    final d = await _folder();
    return [
      await for (final e in d.list())
        if (e is File && e.path.endsWith('.bin')) e.uri.pathSegments.last.replaceAll('.bin', ''),
    ];
  }
}

class MemoryBackend implements StoreBackend {
  final files = <String, String>{};

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String contents) async => files[name] = contents;

  @override
  Future<List<String>> names() async => files.keys.toList();
}
