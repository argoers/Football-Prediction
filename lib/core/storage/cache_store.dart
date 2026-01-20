import 'dart:convert';
import 'package:hive/hive.dart';

class CacheStore {
  CacheStore._();
  static final _box = Hive.box('cache');

  static Future<void> writeJson(String key, Object value) async {
    await _box.put(key, jsonEncode(value));
  }

  static T? readJson<T>(String key) {
    final raw = _box.get(key);
    if (raw is! String) return null;
    try {
      return jsonDecode(raw) as T;
    } catch (_) {
      return null;
    }
  }

  static Future<void> remove(String key) => _box.delete(key);
}