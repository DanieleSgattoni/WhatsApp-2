import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionManager {
  static const _storage = FlutterSecureStorage();

  static Future<void> saveSession({
    required String sessionToken,
    required String username,
    required String fullName,
  }) 
  async {
    await _storage.write(key: 'session_token', value: sessionToken);
    await _storage.write(key: 'username', value: username);
    await _storage.write(key: 'fullname', value: fullName);
  }

  /// Recupera il token di sessione da SharedPreferences
  static Future<String?> getSession() async {
    try {
      final sessionToken = await _storage.read(key: 'session_token');
      return sessionToken;
    } 
    catch (e) {
      return null;
    }
  }

  /// Rimuove il token di sessione da SharedPreferences
  static Future<void> clearSession() async {
    await _storage.delete(key: "session_token");
    await _storage.delete(key: "username");
    await _storage.delete(key: "fullname");
    await _storage.delete(key: "client_key_n");
    await _storage.delete(key: "client_key_d");
    await _storage.delete(key: "client_key_e");
  }

  static Future<String?> getUsername() async {
    return await _storage.read(key: 'username');
  }

  static Future<String?> getFullName() async {
    return await _storage.read(key: 'fullname');
  }

  
}