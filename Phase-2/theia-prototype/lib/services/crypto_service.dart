// AES-256 encryption for medical information (NFR1 / OFR1).
//
// Prototype note: the key is generated once and kept in shared_preferences.
// A production app would keep it in the Android Keystore instead.

import 'package:encrypt/encrypt.dart' as enc;

class CryptoService {
  final enc.Key _key;

  CryptoService(String base64Key) : _key = enc.Key.fromBase64(base64Key);

  static String newKey() => enc.Key.fromSecureRandom(32).base64;

  /// Returns "iv:ciphertext", both base64.
  String encrypt(String plain) {
    final iv = enc.IV.fromSecureRandom(16);
    final e = enc.Encrypter(enc.AES(_key, mode: enc.AESMode.cbc));
    return '${iv.base64}:${e.encrypt(plain, iv: iv).base64}';
  }

  String decrypt(String stored) {
    if (stored.isEmpty) return '';
    final parts = stored.split(':');
    if (parts.length != 2) return '';
    try {
      final e = enc.Encrypter(enc.AES(_key, mode: enc.AESMode.cbc));
      return e.decrypt64(parts[1], iv: enc.IV.fromBase64(parts[0]));
    } catch (_) {
      return ''; // wrong key or corrupted data
    }
  }
}
