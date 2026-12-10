import 'package:hive_flutter/hive_flutter.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstraction over local key-value and Hive box storage.
///
/// Initialized once during app startup so repositories and providers can read
/// and persist state synchronously or asynchronously without touching Hive or
/// SharedPreferences directly from the UI layer.
class LocalStorageService {
  LocalStorageService({
    required this._preferences,
    required this._settingsBox,
    required this._sessionBox,
  });

  final SharedPreferences _preferences;
  final Box<dynamic> _settingsBox;
  final Box<dynamic> _sessionBox;

  static Future<LocalStorageService> initialize() async {
    await Hive.initFlutter();
    final preferences = await SharedPreferences.getInstance();
    final settingsBox = await Hive.openBox<dynamic>(
      AppConstants.settingsBoxName,
    );
    final sessionBox = await Hive.openBox<dynamic>(AppConstants.sessionBoxName);
    return LocalStorageService(
      preferences: preferences,
      settingsBox: settingsBox,
      sessionBox: sessionBox,
    );
  }

  // SharedPreferences helpers for lightweight flags
  bool getBool(String key, {bool defaultValue = false}) {
    return _preferences.getBool(key) ?? defaultValue;
  }

  Future<void> setBool(String key, bool value) async {
    await _preferences.setBool(key, value);
  }

  int getInt(String key, {int defaultValue = 0}) {
    return _preferences.getInt(key) ?? defaultValue;
  }

  Future<void> setInt(String key, int value) async {
    await _preferences.setInt(key, value);
  }

  String? getString(String key) {
    return _preferences.getString(key);
  }

  Future<void> setString(String key, String value) async {
    await _preferences.setString(key, value);
  }

  Future<void> remove(String key) async {
    await _preferences.remove(key);
  }

  // Hive box helpers for structured settings & session records
  T? readSetting<T>(String key) {
    final value = _settingsBox.get(key);
    return value is T ? value : null;
  }

  Future<void> writeSetting(String key, dynamic value) async {
    await _settingsBox.put(key, value);
  }

  T? readSession<T>(String key) {
    final value = _sessionBox.get(key);
    return value is T ? value : null;
  }

  Future<void> writeSession(String key, dynamic value) async {
    await _sessionBox.put(key, value);
  }

  Future<void> clearSession() async {
    await _sessionBox.clear();
  }
}
