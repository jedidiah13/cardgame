import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Keeps small pieces of JSON on the device.
abstract class Store {
  Future<Map<String, dynamic>?> read(String key);
  Future<void> write(String key, Map<String, Object> value);
}

class DeviceStore implements Store {
  final _prefs = SharedPreferencesAsync();

  @override
  Future<Map<String, dynamic>?> read(String key) async {
    final text = await _prefs.getString(key);
    return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
  }

  @override
  Future<void> write(String key, Map<String, Object> value) =>
      _prefs.setString(key, jsonEncode(value));
}
