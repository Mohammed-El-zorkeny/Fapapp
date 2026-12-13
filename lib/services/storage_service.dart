import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'cart_sync_service.dart';

class StorageService {
  static const String _tokenKey = 'auth_token';
  static const String _userDataKey = 'user_data';

  // Save Authentication Token
  Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  // Get Authentication Token
  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  // Save User Data
  Future<void> saveUserData(Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userDataKey, json.encode(userData));
  }

  // Get User Data
  Future<Map<String, dynamic>?> getUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_userDataKey);
    if (data != null) {
      return json.decode(data);
    }
    return null;
  }

  // Get specific field from user data (e.g., nameAr)
  Future<String?> getUserNameAr() async {
    final userData = await getUserData();
    return userData?['nameArabic'];
  }

  // Save user type
  Future<void> saveUserType(String userType) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_type', userType);
  }

  // Get user type
  Future<String?> getUserType() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('user_type');
  }

  // Clear all data (Logout)
  Future<void> clearAll() async {
    // Logout: stop saving the cart and empty it locally (the server copy is kept)
    CartSyncService.instance.stop();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  // Screenshot abuse counter
  static const String _screenshotCountKey = 'screenshot_count';

  Future<int> getScreenshotCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_screenshotCountKey) ?? 0;
  }

  Future<int> incrementScreenshotCount() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt(_screenshotCountKey) ?? 0) + 1;
    await prefs.setInt(_screenshotCountKey, count);
    return count;
  }
}
