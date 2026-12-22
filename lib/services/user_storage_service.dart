import 'package:shared_preferences/shared_preferences.dart';

/// Service responsible for persisting and retrieving user details locally.
class UserStorageService {
  static const String _userNameKey = 'user_name';

  final SharedPreferences _prefs;

  UserStorageService(this._prefs);

  SharedPreferences get prefs => _prefs;

  /// Factory constructor to initialize with SharedPreferences instance.
  static Future<UserStorageService> getInstance() async {
    final prefs = await SharedPreferences.getInstance();
    return UserStorageService(prefs);
  }

  /// Returns the saved username, or null if not yet set.
  String? getUserName() {
    return _prefs.getString(_userNameKey);
  }

  /// Saves or updates the username locally.
  Future<bool> saveUserName(String name) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return false;
    return await _prefs.setString(_userNameKey, trimmedName);
  }

  /// Clears the saved username.
  Future<bool> clearUserName() async {
    return await _prefs.remove(_userNameKey);
  }

  /// Checks if a valid username is saved.
  bool get hasUserName => getUserName()?.isNotEmpty ?? false;
}
