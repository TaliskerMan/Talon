import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper around shared_preferences so the rest of the app never
/// imports the plugin directly (keeps persistence swappable, e.g. for sqlite
/// later, without touching callers).
class LocalStore {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String?> getString(String key) async => (await _prefs).getString(key);
  Future<void> setString(String key, String value) async => (await _prefs).setString(key, value);

  Future<int?> getInt(String key) async => (await _prefs).getInt(key);
  Future<void> setInt(String key, int value) async => (await _prefs).setInt(key, value);

  Future<bool?> getBool(String key) async => (await _prefs).getBool(key);
  Future<void> setBool(String key, bool value) async => (await _prefs).setBool(key, value);

  // Change Comment: Added getDouble and setDouble to support persisting card scale factors
  // (e.g., 0.5 for 50% scale on large 43" monitors) in SharedPreferences.
  Future<double?> getDouble(String key) async => (await _prefs).getDouble(key);
  Future<void> setDouble(String key, double value) async => (await _prefs).setDouble(key, value);
}
