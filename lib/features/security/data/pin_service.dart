import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/credentials.dart';

class SecureCredentials implements CredentialStore {
  SecureCredentials(this.storage);
  final FlutterSecureStorage storage;
  static const _key = 'diary_pin_v1';

  @override
  Future<String?> read() => storage.read(key: _key);

  @override
  Future<void> write(String verifier) => storage.write(key: _key, value: verifier);

  @override
  Future<void> delete() => storage.delete(key: _key);
}

class PinService {
  PinService(this.store);
  final CredentialStore store;
  final _algorithm = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 210000, bits: 256);
  final _clock = Stopwatch()..start();
  Duration _retryAt = Duration.zero;
  int _failures = 0;
  bool _verifying = false;

  static bool validPin(String pin) => RegExp(r'^[0-9]{4,8}$').hasMatch(pin);

  Future<List<int>> _derive(String pin, List<int> salt) async {
    final key = await _algorithm.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    return key.extractBytes();
  }

  Future<bool> enabled() async => await store.read() != null;

  Future<void> set(String pin) async {
    if (!validPin(pin)) throw const FormatException('Invalid PIN');
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final digest = await _derive(pin, salt);
    await store.write('${base64Encode(salt)}:${base64Encode(digest)}');
  }

  Future<void> disable() => store.delete();

  Duration get remaining {
    final delay = _retryAt - _clock.elapsed;
    return delay.isNegative ? Duration.zero : delay;
  }

  Future<bool> verify(String pin) async {
    if (_verifying || remaining > Duration.zero || !validPin(pin)) return false;
    _verifying = true;
    try {
      final value = await store.read();
      if (value == null) return false;
      final parts = value.split(':');
      final expected = base64Decode(parts[1]);
      final actual = await _derive(pin, base64Decode(parts[0]));
      var difference = expected.length ^ actual.length;
      for (var i = 0; i < min(expected.length, actual.length); i++) {
        difference |= expected[i] ^ actual[i];
      }
      if (difference == 0) {
        _failures = 0;
        _retryAt = Duration.zero;
        return true;
      }
      _failures++;
      if (_failures >= 3) {
        _retryAt = _clock.elapsed + Duration(seconds: 1 << min(_failures - 2, 6));
      }
      return false;
    } finally {
      _verifying = false;
    }
  }
}
