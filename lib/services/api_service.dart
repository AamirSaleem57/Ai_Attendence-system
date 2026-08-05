import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'auth_service.dart';

class ApiService {
  final AuthService _auth = AuthService();

  // Dynamic Base URL check for Android Emulator vs Web/Windows
  String get baseUrl {
    if (kIsWeb) {
      return AppConfig.localBaseUrl;
    }
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    return isAndroid ? AppConfig.phpBaseUrl : AppConfig.localBaseUrl;
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await _auth.getToken() ?? '';
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Generic Request Wrapper with Auto-Retry on 401 Unauthenticated
  Future<http.Response> _retryRequest(String method, Uri uri,
      {Map<String, dynamic>? body}) async {
    final headers = await _getHeaders();
    http.Response response;

    if (method == 'GET') {
      response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    } else if (method == 'POST') {
      response = await http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));
    } else if (method == 'PUT') {
      response = await http
          .put(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 15));
    } else {
      response = await http
          .delete(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    }

    if (response.statusCode == 401) {
      // Access token expired, attempt token refresh
      final refreshSuccess = await _auth.refreshToken();
      if (refreshSuccess['success'] == true) {
        // Retry once with new token
        final retryHeaders = await _getHeaders();
        if (method == 'GET') {
          return await http.get(uri, headers: retryHeaders);
        } else if (method == 'POST') {
          return await http.post(uri,
              headers: retryHeaders, body: jsonEncode(body));
        } else if (method == 'PUT') {
          return await http.put(uri,
              headers: retryHeaders, body: jsonEncode(body));
        } else {
          return await http.delete(uri, headers: retryHeaders);
        }
      }
    }
    return response;
  }

  Future<Map<String, dynamic>> _get(String endpoint) async {
    final uri = Uri.parse('$baseUrl$endpoint');
    try {
      final response = await _retryRequest('GET', uri);
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'GET error: $e'};
    }
  }

  Future<Map<String, dynamic>> _post(
      String endpoint, Map<String, dynamic> data) async {
    final uri = Uri.parse('$baseUrl$endpoint');
    try {
      final response = await _retryRequest('POST', uri, body: data);
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'POST error: $e'};
    }
  }

  Future<Map<String, dynamic>> _put(
      String endpoint, Map<String, dynamic> data) async {
    final uri = Uri.parse('$baseUrl$endpoint');
    try {
      final response = await _retryRequest('PUT', uri, body: data);
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'PUT error: $e'};
    }
  }

  Future<Map<String, dynamic>> _delete(String endpoint) async {
    final uri = Uri.parse('$baseUrl$endpoint');
    try {
      final response = await _retryRequest('DELETE', uri);
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'message': 'DELETE error: $e'};
    }
  }

  // ─── Academic Lookups (used during registration & admin) ────
  Future<Map<String, dynamic>> getDepartments() {
    return _get('academic/departments');
  }

  Future<Map<String, dynamic>> getPrograms({int? departmentId}) {
    final params = departmentId != null ? '?department_id=$departmentId' : '';
    return _get('academic/programs$params');
  }

  Future<Map<String, dynamic>> getSemesters({int? programId}) {
    final params = programId != null ? '?program_id=$programId' : '';
    return _get('academic/semesters$params');
  }

  Future<Map<String, dynamic>> getSections({int? semesterId}) {
    final params = semesterId != null ? '?semester_id=$semesterId' : '';
    return _get('academic/sections$params');
  }

  Future<Map<String, dynamic>> getAcademicYears() {
    return _get('academic/years');
  }

  // ─── Students & Teachers CRUD (Admin Compatibility) ─────────
  Future<Map<String, dynamic>> getStudents(
      {String search = '', int? sectionId}) {
    String params = '';
    if (search.isNotEmpty) params += 'search=$search';
    if (sectionId != null)
      params += '${params.isNotEmpty ? '&' : ''}section_id=$sectionId';
    return _get('academic/students${params.isNotEmpty ? '?$params' : ''}');
  }

  Future<Map<String, dynamic>> getTeachers({String search = ''}) {
    return _get('admin/teachers${search.isNotEmpty ? '?search=$search' : ''}');
  }

  Future<Map<String, dynamic>> addStudent(Map<String, dynamic> data) {
    return _post('academic/students', data);
  }

  Future<Map<String, dynamic>> editStudent(Map<String, dynamic> data) {
    final id = data['id'];
    return _put('academic/students/$id', data);
  }

  Future<Map<String, dynamic>> deleteStudent(int id) {
    return _delete('academic/students/$id');
  }

  Future<Map<String, dynamic>> addTeacher(Map<String, dynamic> data) {
    return _post('admin/teachers', data);
  }

  Future<Map<String, dynamic>> editTeacher(Map<String, dynamic> data) {
    final id = data['id'];
    return _put('admin/teachers/$id', data);
  }

  Future<Map<String, dynamic>> deleteTeacher(int id) {
    return _delete('admin/teachers/$id');
  }

  // ─── Profile ────────────────────────────────────────────────
  Future<Map<String, dynamic>> getStudentProfile() {
    return _get('student/profile');
  }

  Future<Map<String, dynamic>> updateStudentProfile(Map<String, dynamic> data) {
    return _put('student/profile', data);
  }

  Future<Map<String, dynamic>> getTeacherProfile() {
    return _get('teacher/profile');
  }

  // ─── Admin Registration & Approval Flow ─────────────────────
  Future<Map<String, dynamic>> inviteUser(String emailOrPhone, String role) {
    return _post(
        'admin/invite', {'email_or_phone': emailOrPhone, 'role': role});
  }

  Future<Map<String, dynamic>> createAdmin(Map<String, dynamic> data) {
    return _post('admin/create-admin', data);
  }

  Future<Map<String, dynamic>> getPendingApprovals() {
    return _get('admin/pending-approvals');
  }

  Future<Map<String, dynamic>> approveUser(int id, String role) {
    return _post('admin/approve-user?id=$id&role=$role', {});
  }

  Future<Map<String, dynamic>> rejectUser(int id, String role) {
    return _post('admin/reject-user?id=$id&role=$role', {});
  }

  // ─── Courses Catalog ────────────────────────────────────────
  Future<Map<String, dynamic>> getCourses() {
    return _get('academic/courses');
  }

  Future<Map<String, dynamic>> addCourse(Map<String, dynamic> data) {
    return _post('academic/courses', data);
  }

  Future<Map<String, dynamic>> editCourse(int id, Map<String, dynamic> data) {
    return _put('academic/courses/$id', data);
  }

  Future<Map<String, dynamic>> deleteCourse(int id) {
    return _delete('academic/courses/$id');
  }

  // ─── Timetable Slots ────────────────────────────────────────
  Future<Map<String, dynamic>> getTimetable(
      {int? teacherId, int? sectionId, String? day}) {
    String params = '';
    if (teacherId != null) params += 'teacher_id=$teacherId';
    if (sectionId != null) {
      params += '${params.isNotEmpty ? '&' : ''}section_id=$sectionId';
    }
    if (day != null) {
      params += '${params.isNotEmpty ? '&' : ''}day_of_week=$day';
    }
    return _get('academic/timetable${params.isNotEmpty ? '?$params' : ''}');
  }

  Future<Map<String, dynamic>> addTimetableSlot(Map<String, dynamic> data) {
    return _post('academic/timetable', data);
  }

  Future<Map<String, dynamic>> deleteTimetableSlot(int id) {
    return _delete('academic/timetable/$id');
  }

  // ─── Attendance marking & reports ───────────────────────────
  Future<Map<String, dynamic>> getAttendance(
      {int? courseId, String? date, int? studentId}) {
    String params = '';
    if (courseId != null) params += 'course_id=$courseId';
    if (date != null) params += '${params.isNotEmpty ? '&' : ''}date_str=$date';
    if (studentId != null) {
      params += '${params.isNotEmpty ? '&' : ''}student_id=$studentId';
    }
    return _get('academic/attendance${params.isNotEmpty ? '?$params' : ''}');
  }

  Future<Map<String, dynamic>> markAttendance(
      List<Map<String, dynamic>> records, int courseId,
      {required String date, required String method}) {
    return _post('academic/attendance', {
      'records': records,
      'course_id': courseId,
      'date': date,
      'method': method
    });
  }

  Future<Map<String, dynamic>> editAttendance(Map<String, dynamic> data) {
    return _put('academic/attendance', data);
  }

  Future<Map<String, dynamic>> markAttendanceManual(
      int studentId, int courseId, String status, String reason) {
    return _post('teacher/mark-attendance-manual', {
      'student_id': studentId,
      'course_id': courseId,
      'status': status,
      'reason': reason
    });
  }

  Future<Map<String, dynamic>> recognizeClassroomFace(
      String base64Image, int courseId,
      {String? gpsLocation, String? deviceInfo}) {
    return _post('teacher/recognize-classroom-face', {
      'image_base64': base64Image,
      'course_id': courseId,
      if (gpsLocation != null) 'gps_location': gpsLocation,
      if (deviceInfo != null) 'device_info': deviceInfo,
    });
  }

  // ─── Attendance Sessions (new session-based flow) ──────────
  Future<Map<String, dynamic>> startSession(int lectureId,
      {required DateTime startTime, required DateTime endTime}) {
    return _post('attendance/sessions', {
      'lecture_id': lectureId,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime.toIso8601String(),
    });
  }

  Future<Map<String, dynamic>> closeSession(int sessionId) {
    return _put('attendance/sessions/$sessionId/close', {});
  }

  Future<Map<String, dynamic>> batchRecognizeClassroom(
      String base64Image, int sessionId,
      {String? gpsLocation, String? deviceInfo}) {
    return _post('attendance/sessions/recognize-classroom', {
      'image_base64': base64Image,
      'attendance_session_id': sessionId,
      if (gpsLocation != null) 'gps_location': gpsLocation,
      if (deviceInfo != null) 'device_info': deviceInfo,
    });
  }

  Future<Map<String, dynamic>> syncOfflineAttendance(
      int sessionId, List<Map<String, dynamic>> records) {
    return _post('attendance/sync-offline', {
      'session_id': sessionId,
      'records': records,
    });
  }

  // ─── Subject Allocations ──────────────────────────────────
  Future<Map<String, dynamic>> getSubjectAllocations({int? teacherId}) {
    final params = teacherId != null ? '?teacher_id=$teacherId' : '';
    return _get('academic/allocations$params');
  }

  Future<Map<String, dynamic>> getCourseStudents(int courseId) {
    return _get('teacher/students?course_id=$courseId');
  }

  // ─── Face Version History (Admin) ──────────────────────────
  Future<Map<String, dynamic>> getFaceVersions(int studentId) {
    return _get('admin/student/$studentId/face-versions');
  }

  Future<Map<String, dynamic>> rollbackFace(int studentId, int version) {
    return _post('admin/student/$studentId/rollback-face/$version', {});
  }

  // ─── Student Face Enrollment Flow ───────────────────────────
  Future<Map<String, dynamic>> verifyEnrollmentFrame(
      String base64Image, String expectedPose) {
    return _post('student/verify-enrollment-frame',
        {'image_base64': base64Image, 'expected_pose': expectedPose});
  }

  Future<Map<String, dynamic>> registerFaceDataset(
      List<Map<String, dynamic>> frames) {
    return _post('student/register-face-dataset', {'frames': frames});
  }

  Future<Map<String, dynamic>> getAttendanceAnalytics() {
    return _get('student/attendance-analytics');
  }

  // ─── Leave Requests ─────────────────────────────────────────
  Future<Map<String, dynamic>> submitLeave(
      DateTime start, DateTime end, String reason) {
    return _post('student/apply-leave', {
      'start_date': start.toIsoformatString(),
      'end_date': end.toIsoformatString(),
      'reason': reason
    });
  }

  Future<Map<String, dynamic>> getStudentLeaves() {
    return _get('student/leave-requests');
  }

  Future<Map<String, dynamic>> getTeacherLeaves() {
    return _get('teacher/leave-requests');
  }

  Future<Map<String, dynamic>> reviewLeave(int id, String status) {
    return _post('teacher/review-leave?id=$id&status_str=$status', {});
  }

  Future<Map<String, dynamic>> getLeaveRequests(
      {int? teacherId, int? studentId}) {
    if (studentId != null) {
      return _get('student/leave-requests');
    }
    return _get('teacher/leave-requests');
  }

  Future<Map<String, dynamic>> updateLeave(Map<String, dynamic> data) {
    final id = data['id'];
    final status = data['status'];
    return _post('teacher/review-leave?id=$id&status_str=$status', {});
  }

  // ─── Corrections requests ───────────────────────────────────
  Future<Map<String, dynamic>> submitCorrection(Map<String, dynamic> data) {
    return _post('student/correction-request', data);
  }

  Future<Map<String, dynamic>> getStudentCorrections() {
    return _get('student/correction-requests');
  }

  Future<Map<String, dynamic>> getTeacherCorrections() {
    return _get('teacher/correction-requests');
  }

  Future<Map<String, dynamic>> reviewCorrection(
      int id, String status, String remarks) {
    return _post('teacher/review-correction?id=$id',
        {'status': status, 'remarks': remarks});
  }

  // ─── Assignments & Announcements ────────────────────────────
  Future<Map<String, dynamic>> uploadAssignment(Map<String, dynamic> data) {
    return _post('teacher/upload-assignment', data);
  }

  Future<Map<String, dynamic>> postAnnouncement(Map<String, dynamic> data) {
    return _post('teacher/post-announcement', data);
  }

  // ─── Assignments & Announcements (Student) ───────────────────
  Future<Map<String, dynamic>> getStudentAssignments() {
    return _get('student/assignments');
  }

  Future<Map<String, dynamic>> submitAssignment({
    required int assignmentId,
    required String fileBase64,
    required String fileName,
    String? remarks,
  }) {
    return _post('student/submit-assignment', {
      'assignment_id': assignmentId,
      'file_base64': fileBase64,
      'file_name': fileName,
      'remarks': remarks,
    });
  }

  Future<Map<String, dynamic>> getStudentAnnouncements() {
    return _get('student/announcements');
  }

  // ─── Notifications ──────────────────────────────────────────
  Future<Map<String, dynamic>> getNotifications(
      {bool unreadOnly = false, int? receiverId}) {
    return _get('notifications${unreadOnly ? '?unread_only=true' : ''}');
  }

  Future<Map<String, dynamic>> sendNotification(Map<String, dynamic> data) {
    return _post('notifications', data);
  }

  Future<Map<String, dynamic>> markNotificationRead(int id) {
    return _put('notifications/$id/read', {});
  }

  Future<Map<String, dynamic>> markAllNotificationsRead() {
    return _put('notifications/read-all', {});
  }

  Future<Map<String, dynamic>> getUnreadNotificationCount() {
    return _get('notifications/unread-count');
  }

  // ─── Admins & Settings ─────────────────────────────────────
  Future<Map<String, dynamic>> getAdmins() {
    return _get('admin/admins');
  }

  Future<Map<String, dynamic>> getSettings() {
    return _get('admin/settings');
  }

  Future<Map<String, dynamic>> updateSetting(Map<String, dynamic> data) {
    return _put('admin/settings', data);
  }

  // ─── Audit Logs ─────────────────────────────────────────────
  Future<Map<String, dynamic>> getAuditLogs({int limit = 100, int offset = 0}) {
    return _get('admin/audit-logs?limit=$limit&offset=$offset');
  }

  // ─── Backups ────────────────────────────────────────────────
  Future<Map<String, dynamic>> getBackups() {
    return _get('admin/backups');
  }

  Future<Map<String, dynamic>> createBackup() {
    return _post('admin/backup', {});
  }

  Future<Map<String, dynamic>> restoreBackup(String filename) {
    return _post('admin/restore?filename=$filename', {});
  }

  // ─── Dashboard aggregation ────────────────────────────────
  Future<Map<String, dynamic>> getAdminDashboard() {
    return _get('admin/dashboard');
  }

  Future<Map<String, dynamic>> getTeacherDashboard() {
    return _get('teacher/dashboard');
  }

  Future<Map<String, dynamic>> getStudentDashboard() {
    return _get('student/dashboard');
  }

  // ─── Configuration Settings & Telemetry ─────────────────────
  Future<Map<String, dynamic>> getSystemSettings() {
    return _get('admin/settings');
  }

  Future<Map<String, dynamic>> updateSystemSettings(Map<String, dynamic> data) {
    return _put('admin/settings', data);
  }

  Future<Map<String, dynamic>> getSystemMetrics() {
    return _get('system/metrics');
  }

  Future<Map<String, dynamic>> generateMockData() {
    return _post('system/generate-mock-data', {});
  }

  Future<Map<String, dynamic>> editTimetableSlot(Map<String, dynamic> data) {
    return _put('academic/timetable/${data['id']}', data);
  }
}

// Extension to format DateTime easily
extension DateTimeFormat on DateTime {
  String toIsoformatString() {
    return "${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}";
  }
}
