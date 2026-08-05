import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/offline_attendance_db.dart';

class StartAttendance extends StatefulWidget {
  const StartAttendance({super.key});
  @override
  State<StartAttendance> createState() => _StartAttendanceState();
}

class _StartAttendanceState extends State<StartAttendance> {
  final _api = ApiService();
  final _auth = AuthService();
  final _offlineDb = OfflineAttendanceDb();

  final List _courses = [];
  int? _selectedCourseId;
  int _teacherId = 0;

  final List<Map<String, dynamic>> _attendanceList = [];
  List<Map<String, dynamic>> _enrolledStudents = [];
  bool _loadingCourses = true;
  bool _submitting = false;
  bool _recognizing = false;
  int? _sessionId;
  int _offlinePending = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final userId = await _auth.getUserId();
    final tRes = await _api.getTeachers();
    for (final t in (tRes['data'] as List? ?? [])) {
      if ((t['user_id'] is int
              ? t['user_id']
              : int.tryParse('${t['user_id']}')) ==
          userId) {
        _teacherId = t['id'] is int ? t['id'] : int.tryParse('${t['id']}') ?? 0;
        break;
      }
    }

    final ttRes = await _api.getTimetable(teacherId: _teacherId);
    if (ttRes['success'] == true) {
      final slots = ttRes['data'] as List? ?? [];
      final seenIds = <int>{};
      for (final s in slots) {
        final cid = s['subject_allocation_id'] is int
            ? s['subject_allocation_id']
            : int.tryParse('${s['subject_allocation_id']}') ?? 0;
        if (cid > 0 && seenIds.add(cid)) {
          _courses.add({
            'id': cid,
            'name': s['subject_name'] ?? '',
            'code': s['subject_code'] ?? '',
            'start_time': s['start_time'] ?? '',
            'end_time': s['end_time'] ?? '',
          });
        }
      }
    }

    if (_courses.isNotEmpty) _selectedCourseId = _courses[0]['id'];
    final pending = await _offlineDb.getPendingSyncCount();
    setState(() {
      _loadingCourses = false;
      _offlinePending = pending;
    });
  }

  Future<void> _loadEnrolledStudents() async {
    if (_selectedCourseId == null) return;
    final res = await _api.getCourseStudents(_selectedCourseId!);
    if (res['success'] == true) {
      final data = res['data'] as List? ?? [];
      setState(() {
        _enrolledStudents = data.cast<Map<String, dynamic>>();
      });
    }
  }

  Future<void> _captureAndRecognize() async {
    if (_selectedCourseId == null) {
      _showSnack('Select a course first');
      return;
    }

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
          source: ImageSource.camera, maxWidth: 1280, maxHeight: 960);
      if (picked == null) return;

      setState(() => _recognizing = true);
      final bytes = await picked.readAsBytes();
      final b64 = base64Encode(bytes);

      final result = await _api.recognizeClassroomFace(b64, _selectedCourseId!);
      setState(() => _recognizing = false);

      if (result['success'] == true) {
        final results = result['results'] as List? ?? [];
        final markedCount = result['marked_count'] ?? 0;

        await _loadEnrolledStudents();

        for (final r in results) {
          if (r['success'] == true && r['student_id'] != null) {
            final sid = r['student_id'];
            final exists = _attendanceList.any((a) => a['student_id'] == sid);
            if (!exists) {
              _attendanceList.add({
                'student_id': sid,
                'name': r['name'] ?? 'Unknown',
                'roll_number': r['roll_number'] ?? '',
                'status': r['attendance_status'] ?? 'present',
                'confidence': r['confidence'] ?? 0,
              });
            }
          }
        }

        setState(() {});

        _showSnack('$markedCount students marked present');
      } else {
        _showSnack(result['message'] ?? 'Recognition failed');
      }
    } catch (e) {
      setState(() => _recognizing = false);
      _showSnack('Camera error: $e');
    }
  }

  void _toggleStatus(int index) {
    final statuses = ['present', 'absent', 'late', 'excused'];
    final current = _attendanceList[index]['status'];
    final idx = statuses.indexOf(current);
    final next = statuses[(idx + 1) % statuses.length];
    setState(() => _attendanceList[index]['status'] = next);
  }

  Future<void> _submit() async {
    if (_attendanceList.isEmpty) {
      _showSnack('No attendance records to submit');
      return;
    }

    setState(() => _submitting = true);

    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    final List<Map<String, dynamic>> records = [];
    final markedIds = _attendanceList.map((a) => a['student_id']).toSet();

    for (final enrolled in _enrolledStudents) {
      final eid = enrolled['student_id'] is int
          ? enrolled['student_id']
          : int.tryParse('${enrolled['student_id']}') ?? 0;
      if (markedIds.contains(eid)) {
        final marked =
            _attendanceList.firstWhere((a) => a['student_id'] == eid);
        records.add({'student_id': eid, 'status': marked['status']});
      } else {
        records.add({'student_id': eid, 'status': 'absent'});
      }
    }

    if (records.isEmpty) {
      for (final a in _attendanceList) {
        records.add({'student_id': a['student_id'], 'status': a['status']});
      }
    }

    bool success = false;
    try {
      final res = await _api.markAttendance(
        records,
        _selectedCourseId!,
        date: dateStr,
        method: 'face',
      );
      success = res['success'] == true;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(res['message'] ??
              (success ? 'Attendance submitted' : 'Submission failed')),
          backgroundColor: success ? Colors.green : Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (_) {
      await _offlineDb.cacheBatch(sessionId: _sessionId ?? 0, records: records);
      success = true;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No network — saved offline'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }

    setState(() => _submitting = false);

    if (success && mounted) {
      Navigator.pop(context);
    }
  }

  void _showSnack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mark Attendance'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
        actions: [
          if (_offlinePending > 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('$_offlinePending pending',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white)),
                ),
              ),
            ),
        ],
      ),
      body: _loadingCourses
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.grey[50],
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _selectedCourseId,
                    decoration: InputDecoration(
                      labelText: 'Select Course',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    items: _courses
                        .map((c) => DropdownMenuItem<int>(
                              value: c['id'] as int,
                              child: Text('${c['name']} (${c['code']})',
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedCourseId = v;
                        _attendanceList.clear();
                        _enrolledStudents.clear();
                      });
                    },
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: _recognizing ? null : _captureAndRecognize,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppConfig.teacherColor,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: _recognizing
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.camera_alt, size: 28),
                      label: Text(
                          _recognizing
                              ? 'Recognizing...'
                              : 'Capture Classroom & Recognize',
                          style: const TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    children: [
                      Text('Marked (${_attendanceList.length})',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 16)),
                      if (_enrolledStudents.isNotEmpty)
                        Text(' / ${_enrolledStudents.length} enrolled',
                            style: TextStyle(
                                color: Colors.grey[500], fontSize: 13)),
                      const Spacer(),
                      Text('Tap to toggle',
                          style:
                              TextStyle(color: Colors.grey[500], fontSize: 12)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: _attendanceList.isEmpty
                      ? Center(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.face, size: 64, color: Colors.grey[300]),
                            const SizedBox(height: 8),
                            Text('No students marked yet',
                                style: TextStyle(color: Colors.grey[500])),
                            const SizedBox(height: 4),
                            Text('Capture classroom to recognize all faces',
                                style: TextStyle(
                                    color: Colors.grey[400], fontSize: 12)),
                          ]),
                        )
                      : ListView.builder(
                          itemCount: _attendanceList.length,
                          itemBuilder: (_, i) {
                            final a = _attendanceList[i];
                            final statusColor = a['status'] == 'present'
                                ? Colors.green
                                : a['status'] == 'absent'
                                    ? Colors.red
                                    : a['status'] == 'late'
                                        ? Colors.orange
                                        : Colors.blue;
                            return Card(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 3),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor:
                                      statusColor.withOpacity(0.15),
                                  child: Text(a['status'][0].toUpperCase(),
                                      style: TextStyle(
                                          color: statusColor,
                                          fontWeight: FontWeight.bold)),
                                ),
                                title: Text(a['name'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w500)),
                                subtitle: Text(
                                  '${a['roll_number'] ?? ''}${(a['confidence'] as num?) != null ? ' • ${(a['confidence'] as num).toStringAsFixed(1)}%' : ''}',
                                  style: TextStyle(
                                      color: Colors.grey[600], fontSize: 12),
                                ),
                                trailing: GestureDetector(
                                  onTap: () => _toggleStatus(i),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                        a['status'][0].toUpperCase() +
                                            a['status'].substring(1),
                                        style: TextStyle(
                                            color: statusColor,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12)),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6F00),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check_circle),
                      label: Text(
                          _submitting ? 'Saving...' : 'Submit Attendance',
                          style: const TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
