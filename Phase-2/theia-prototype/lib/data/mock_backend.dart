// Emulated backend server. It stores one JSON document in shared_preferences
// and adds a short delay to each call to mimic network latency.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class MockBackend {
  static const _dbKey = 'theia_db_v1';
  static const _cryptoKey = 'theia_aes_key';
  static const latency = Duration(milliseconds: 150);

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _p async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<Map<String, dynamic>?> load() async {
    final raw = (await _p).getString(_dbKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null; // corrupted store: caller reseeds
    }
  }

  Future<void> save(Map<String, dynamic> db) async {
    await Future.delayed(latency);
    await (await _p).setString(_dbKey, jsonEncode(db));
  }

  Future<void> clear() async => (await _p).remove(_dbKey);

  Future<String?> readKey() async => (await _p).getString(_cryptoKey);
  Future<void> writeKey(String k) async => (await _p).setString(_cryptoKey, k);
}
