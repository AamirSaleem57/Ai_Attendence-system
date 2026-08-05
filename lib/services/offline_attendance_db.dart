import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class OfflineAttendanceDb {
  static const String _offlineCacheKey = 'offline_attendance_records';
  final ApiService _api = ApiService();

  // Cache attendance record locally (session-based)
  Future<void> cacheAttendance({
    required int sessionId,
    required int studentId,
    required String status,
    String? confidence,
    String? capturedImage,
    String? deviceInfo,
    String? gpsLocation,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getStringList(_offlineCacheKey) ?? [];

    final record = {
      'session_id': sessionId,
      'student_id': studentId,
      'status': status,
      'time_in': DateTime.now().toIso8601String().split('T')[1].substring(0, 8),
      if (confidence != null) 'confidence': confidence,
      if (capturedImage != null) 'captured_image': capturedImage,
      if (deviceInfo != null) 'device_info': deviceInfo,
      if (gpsLocation != null) 'gps_location': gpsLocation,
    };

    cached.add(jsonEncode(record));
    await prefs.setStringList(_offlineCacheKey, cached);
  }

  // Cache multiple records for same session at once (batch)
  Future<void> cacheBatch({
    required int sessionId,
    required List<Map<String, dynamic>> records,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getStringList(_offlineCacheKey) ?? [];

    for (final r in records) {
      final record = {
        'session_id': sessionId,
        'student_id': r['student_id'],
        'status': r['status'],
        'time_in': DateTime.now().toIso8601String().split('T')[1].substring(0, 8),
        if (r['confidence'] != null) 'confidence': '${r['confidence']}',
        if (r['captured_image'] != null) 'captured_image': r['captured_image'],
        if (r['device_info'] != null) 'device_info': r['device_info'],
        if (r['gps_location'] != null) 'gps_location': r['gps_location'],
      };
      cached.add(jsonEncode(record));
    }

    await prefs.setStringList(_offlineCacheKey, cached);
  }

  // Get cached records
  Future<List<Map<String, dynamic>>> getOfflineRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getStringList(_offlineCacheKey) ?? [];

    return cached
        .map((item) => jsonDecode(item) as Map<String, dynamic>)
        .toList();
  }

  // Get records grouped by session
  Future<Map<int, List<Map<String, dynamic>>>> getRecordsBySession() async {
    final records = await getOfflineRecords();
    final Map<int, List<Map<String, dynamic>>> grouped = {};
    for (final r in records) {
      final sid = r['session_id'] is int ? r['session_id'] : int.tryParse('${r['session_id']}') ?? 0;
      grouped.putIfAbsent(sid, () => []).add(r);
    }
    return grouped;
  }

  // Clear cached records
  Future<void> clearOfflineRecords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_offlineCacheKey);
  }

  // Synchronize cached records with FastAPI (POST /attendance/sync-offline)
  Future<Map<String, dynamic>> syncOfflineRecords() async {
    final grouped = await getRecordsBySession();
    if (grouped.isEmpty) {
      return {'success': true, 'message': 'No offline records to synchronize.'};
    }

    int totalSuccess = 0;
    int totalFail = 0;
    List<Map<String, dynamic>> allFailed = [];

    for (final entry in grouped.entries) {
      final sessionId = entry.key;
      final records = entry.value;

      try {
        final result = await _api.syncOfflineAttendance(sessionId, records);
        if (result['success'] == true) {
          totalSuccess += records.length;
        } else {
          totalFail += records.length;
          allFailed.addAll(records);
        }
      } catch (_) {
        totalFail += records.length;
        allFailed.addAll(records);
      }
    }

    // Save back failed records
    final prefs = await SharedPreferences.getInstance();
    if (allFailed.isEmpty) {
      await prefs.remove(_offlineCacheKey);
    } else {
      final failedJson = allFailed.map((r) => jsonEncode(r)).toList();
      await prefs.setStringList(_offlineCacheKey, failedJson);
    }

    return {
      'success': totalFail == 0,
      'message': 'Sync completed. Success: $totalSuccess, Failed: $totalFail',
      'success_count': totalSuccess,
      'fail_count': totalFail
    };
  }

  // Get pending count
  Future<int> getPendingSyncCount() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getStringList(_offlineCacheKey) ?? [];
    return cached.length;
  }
}
