import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class FaceApiService {
  String get _baseUrl {
    if (kIsWeb) {
      return AppConfig.localBaseUrl;
    }
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    return isAndroid ? AppConfig.pythonBaseUrl : AppConfig.localBaseUrl;
  }

  final Duration _timeout = const Duration(seconds: 30);

  Future<Map<String, dynamic>> checkHealth() async {
    try {
      final response = await http
          .get(Uri.parse('${_baseUrl}health'))
          .timeout(const Duration(seconds: 5));
      return jsonDecode(response.body);
    } catch (e) {
      return {'status': 'offline', 'message': 'AI backend unreachable: $e'};
    }
  }

  Future<Map<String, dynamic>> registerFace(String studentId, String base64Image) async {
    try {
      final response = await http
          .post(
            Uri.parse('${_baseUrl}register-face'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'student_id': studentId, 'image': base64Image}),
          )
          .timeout(_timeout);
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'Face registration error: $e'};
    }
  }

  Future<Map<String, dynamic>> recognizeFace(String base64Image) async {
    try {
      final response = await http
          .post(
            Uri.parse('${_baseUrl}recognize-face'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'image': base64Image}),
          )
          .timeout(_timeout);
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'status': 'error', 'message': 'Recognition error: $e'};
    }
  }

  Future<Map<String, dynamic>> deleteFace(String studentId) async {
    try {
      final response = await http
          .post(
            Uri.parse('${_baseUrl}delete-face'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'student_id': studentId}),
          )
          .timeout(const Duration(seconds: 10));
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'Face deletion error: $e'};
    }
  }
}
