import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _storage = FlutterSecureStorage();
  static const _keyToken = 'github_token';
  static const _keyLang = 'app_lang';
  static const _keyUsername = 'github_username';
  static const _keyTrackedRepos = 'tracked_repos';

  static Future<void> saveToken(String token) async {
    await _storage.write(key: _keyToken, value: token.trim());
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: _keyToken);
  }

  static Future<void> clearAuth() async {
    await _storage.delete(key: _keyToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUsername);
  }

  static Future<void> saveLanguage(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLang, lang);
  }

  static Future<String> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLang) ?? 'ar';
  }

  static Future<void> saveUsername(String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUsername, username);
  }

  static Future<String?> getUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUsername);
  }

  static Future<void> addTrackedRepo(String repoName) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_keyTrackedRepos) ?? <String>[];
    if (!list.contains(repoName)) {
      list.add(repoName);
      await prefs.setStringList(_keyTrackedRepos, list);
    }
  }

  static Future<void> removeTrackedRepo(String repoName) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_keyTrackedRepos) ?? <String>[];
    list.remove(repoName);
    await prefs.setStringList(_keyTrackedRepos, list);
  }

  static Future<Set<String>> getTrackedRepos() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_keyTrackedRepos) ?? <String>[]).toSet();
  }
}
