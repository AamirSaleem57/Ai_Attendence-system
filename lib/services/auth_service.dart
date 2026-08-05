import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _userIdKey = 'user_id';
  static const String _userRoleKey = 'user_role';
  static const String _userNameKey = 'user_name';
  static const String _userEmailKey = 'user_email';
  static const String _isLoggedInKey = 'is_logged_in';

  // Dynamic Base URL check for Android Emulator vs Web/Windows
  String get baseUrl {
    if (kIsWeb) {
      return AppConfig.localBaseUrl;
    }
    // On windows or web, localhost works. For Android, use 10.0.2.2
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    return isAndroid ? AppConfig.phpBaseUrl : AppConfig.localBaseUrl;
  }

  Future<Map<String, dynamic>> login(String email, String password, String role) async {
    final uri = Uri.parse('${baseUrl}auth/login');
    try {
      final response = await http
          .post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode({
            'email': email,
            'password': password,
            'role': role,
          }))
          .timeout(const Duration(seconds: 15));

      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && result['access_token'] != null) {
        await _saveSession(result['access_token'], result['refresh_token'], result['user']);
        return {'success': true, 'user': result['user']};
      } else {
        return {'success': false, 'message': result['detail'] ?? 'Login failed'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  Future<Map<String, dynamic>> refreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refresh = prefs.getString(_refreshTokenKey) ?? '';
    
    if (refresh.isEmpty) {
      return {'success': false, 'message': 'No refresh token available'};
    }

    final uri = Uri.parse('${baseUrl}auth/refresh');
    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refresh})
      );
      
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && result['access_token'] != null) {
        await prefs.setString(_tokenKey, result['access_token']);
        return {'success': true};
      }
    } catch (e) {
      return {'success': false, 'message': 'Token refresh failed: $e'};
    }
    return {'success': false, 'message': 'Token refresh failed'};
  }

  Future<void> _saveSession(String token, String refreshToken, Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_refreshTokenKey, refreshToken);
    await prefs.setInt(_userIdKey, user['id'] ?? 0);
    await prefs.setString(_userRoleKey, user['role'] ?? '');
    await prefs.setString(_userNameKey, user['name'] ?? '');
    await prefs.setString(_userEmailKey, user['email'] ?? '');
    await prefs.setBool(_isLoggedInKey, true);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_userRoleKey);
    await prefs.remove(_userNameKey);
    await prefs.remove(_userEmailKey);
    await prefs.setBool(_isLoggedInKey, false);
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<int> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_userIdKey) ?? 0;
  }

  Future<String?> getRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userRoleKey);
  }

  Future<String?> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userNameKey);
  }

  Future<String?> getUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userEmailKey);
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isLoggedInKey) ?? false;
  }

  // Forgot password OTP request
  Future<Map<String, dynamic>> requestResetCode(String email) async {
    try {
      final response = await http.post(
        Uri.parse('${baseUrl}auth/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email})
      );
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Reset password verification
  Future<Map<String, dynamic>> verifyAndResetPassword(String email, String otp, String newPassword) async {
    try {
      final response = await http.post(
        Uri.parse('${baseUrl}auth/reset-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'otp_code': otp,
          'new_password': newPassword
        })
      );
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }
}
