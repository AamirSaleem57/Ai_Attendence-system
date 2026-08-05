import 'package:flutter/material.dart';

class AppConfig {
  static const String appName = 'AI Smart Attendance';
  static const String appVersion = '1.0.0';

  // Unified FastAPI Backend
  static const String phpBaseUrl =
      'http://10.47.201.18:8000/api/v1/'; // LAN IP for real Android device; use 10.0.2.2 for emulator
  static const String pythonBaseUrl = 'http://10.47.201.18:8000/api/v1/';

  // Local host references for desktop/web testing
  static const String localBaseUrl = 'http://localhost:8000/api/v1/';

  // Role Colors
  static const Color superAdminColor = Color(0xFF0F172A); // Slate 900
  static const Color adminColor = Color(0xFF1E3A5F);
  static const Color teacherColor = Color(0xFF2E7D32);
  static const Color studentColor = Color(0xFF6A1B9A);

  // SharedPrefs Keys
  static const String prefIsLoggedIn = 'is_logged_in';
  static const String prefUserRole = 'user_role';
  static const String prefUserId = 'user_id';
  static const String prefUserName = 'user_name';
  static const String prefUserEmail = 'user_email';

  // Attendance Status
  static const String statusPresent = 'present';
  static const String statusAbsent = 'absent';
  static const String statusLate = 'late';
  static const String statusExcused = 'excused';

  // Marking Methods
  static const String methodFace = 'face';
  static const String methodManual = 'manual';

  // Role names
  static const String roleSuperAdmin = 'super_admin';
  static const String roleAdmin = 'admin';
  static const String roleTeacher = 'teacher';
  static const String roleStudent = 'student';
}
