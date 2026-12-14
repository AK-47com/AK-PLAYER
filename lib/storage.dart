import 'package:shared_preferences/shared_preferences.dart';

/// Saves the login on this device so you don't type it every time.
///
/// NOTE: shared_preferences is NOT encrypted. Fine for a personal app on
/// your own phone/TV. Before publishing, switch to flutter_secure_storage.
class SavedLogin {
  final String server;
  final String username;
  final String password;
  SavedLogin(this.server, this.username, this.password);
}

class LoginStorage {
  static const _kServer = 'server';
  static const _kUser = 'username';
  static const _kPass = 'password';

  static Future<SavedLogin?> load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_kServer);
    final u = p.getString(_kUser);
    final pw = p.getString(_kPass);
    if (s == null || u == null || pw == null) return null;
    return SavedLogin(s, u, pw);
  }

  static Future<void> save(SavedLogin login) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kServer, login.server);
    await p.setString(_kUser, login.username);
    await p.setString(_kPass, login.password);
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kServer);
    await p.remove(_kUser);
    await p.remove(_kPass);
  }
}
