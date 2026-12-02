import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';


/// Argon2id con parámetros OWASP (2024): m=19456 KiB, t=2, p=1.
/// Formato PHC: $argon2id$v=19$m=19456,t=2,p=1$<salt_b64url>$<hash_b64url>
class PasswordHasher {

  static final Random _rnd = Random.secure();

  Future<String> hash(String plain) async {
    final salt = List<int>.generate(16, (_) => _rnd.nextInt(256));
    final hashBytes = await _derive(plain: plain, salt: salt, m: 19456, t: 2, p: 1, hashLen: 32);
    return '\$argon2id\$v=19\$m=19456,t=2,p=1\$${_b64(salt)}\$${_b64(hashBytes)}';

  }

  Future<bool> verify(String plain, String encoded) async {

    try {
      final parts = encoded.split(r'$');
      if (parts.length != 6 || parts[1] != 'argon2id') return false;
      final params = _parseParams(parts[3]);
      final salt   = _unb64(parts[4]);
      final expect = _unb64(parts[5]);
      final got = await _derive(
          plain: plain, salt: salt, m: params.m, t: params.t, p: params.p, hashLen: expect.length);
      return _ctEquals(got, expect);
    } catch (_) {
      return false;
    }

  }

  Future<List<int>> _derive({

    required String plain,
    required List<int> salt,
    required int m,
    required int t,
    required int p,
    required int hashLen,
  }) async {
    final argon2 = Argon2id(memory: m, iterations: t, parallelism: p, hashLength: hashLen);
    final key = await argon2.deriveKey(secretKey: SecretKey(utf8.encode(plain)), nonce: salt);
    return key.extractBytes();

  }

  _ArgonParams _parseParams(String s) {

    int? m, t, p;

    for (final kv in s.split(',')) {
      final eq = kv.indexOf('=');
      if (eq <= 0) continue;
      final k = kv.substring(0, eq);
      final v = int.tryParse(kv.substring(eq + 1));
      if (v == null) continue;
      switch (k) {
        case 'm': m = v; break;
        case 't': t = v; break;
        case 'p': p = v; break;
      }
    }

    if (m == null || t == null || p == null) throw const FormatException('Argon2 params');

    return _ArgonParams(m, t, p);

  }

  String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

  List<int> _unb64(String s) => base64Url.decode(s + '=' * ((4 - s.length % 4) % 4));

  bool _ctEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var d = 0;
    for (var i = 0; i < a.length; i++) { d |= a[i] ^ b[i]; }
    return d == 0;
  }
}


class _ArgonParams { 
  final int m, t, p; 
  const _ArgonParams(this.m, this.t, this.p); 
}



