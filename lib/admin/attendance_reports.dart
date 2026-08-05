import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class AttendanceReports extends StatefulWidget {
  const AttendanceReports({super.key});
  @override
  State<AttendanceReports> createState() => _AttendanceReportsState();
}

class _AttendanceReportsState extends State<AttendanceReports> {
  final _api = ApiService();
  List _courses = [];
  List _records = [];
  int? _selectedCourseId;
  DateTime _selectedDate = DateTime.now();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    final res = await _api.getCourses();
    if (res['success'] == true) {
      setState(() => _courses = res['data'] ?? []);
      if (_courses.isNotEmpty) {
        _selectedCourseId = int.tryParse('${_courses[0]['id']}');
        _loadAttendance();
      }
    }
  }

  Future<void> _loadAttendance() async {
    if (_selectedCourseId == null) return;
    setState(() => _loading = true);
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final res =
        await _api.getAttendance(courseId: _selectedCourseId, date: dateStr);
    if (res['success'] == true) {
      setState(() => _records = res['data'] ?? []);
    }
    setState(() => _loading = false);
  }

  int get _presentCount =>
      _records.where((r) => r['status'] == 'present').length;
  int get _absentCount => _records.where((r) => r['status'] == 'absent').length;
  int get _lateCount => _records.where((r) => r['status'] == 'late').length;
  int get _excusedCount =>
      _records.where((r) => r['status'] == 'excused').length;
  double get _percent => _records.isEmpty
      ? 0
      : (_presentCount + _lateCount) / _records.length * 100;

  Color _statusColor(String status) {
    switch (status) {
      case 'present':
        return Colors.green;
      case 'absent':
        return Colors.red;
      case 'late':
        return Colors.orange;
      case 'excused':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'present':
        return 'P';
      case 'absent':
        return 'A';
      case 'late':
        return 'L';
      case 'excused':
        return 'E';
      default:
        return '?';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance Reports'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Filter bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[50],
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _selectedCourseId,
                    decoration: InputDecoration(
                      labelText: 'Course',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                    items: _courses
                        .map((c) => DropdownMenuItem(
                              value: int.tryParse('${c['id']}'),
                              child: Text('${c['name']} (${c['code']})',
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      _selectedCourseId = v;
                      _loadAttendance();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      _selectedDate = picked;
                      _loadAttendance();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_today, size: 18),
                        const SizedBox(width: 6),
                        Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Summary
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _summaryChip('Present', _presentCount, Colors.green),
                _summaryChip('Absent', _absentCount, Colors.red),
                _summaryChip('Late', _lateCount, Colors.orange),
                _summaryChip('Excused', _excusedCount, Colors.blue),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppConfig.adminColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('${_percent.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppConfig.adminColor,
                        fontSize: 16,
                      )),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _records.isEmpty
                    ? const Center(child: Text('No records for this date'))
                    : ListView.builder(
                        itemCount: _records.length,
                        itemBuilder: (_, i) {
                          final r = _records[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  _statusColor(r['status'] ?? 'absent')
                                      .withOpacity(0.15),
                              child: Text(_statusLabel(r['status'] ?? 'absent'),
                                  style: TextStyle(
                                    color:
                                        _statusColor(r['status'] ?? 'absent'),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  )),
                            ),
                            title: Text(r['student_name'] ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500)),
                            subtitle: Text(
                                '${r['student_code'] ?? ''} • ${_fmtTime(r['time_in'])}'),
                            trailing: DropdownButton<String>(
                              value: r['status'] ?? 'absent',
                              underline: const SizedBox(),
                              items: ['present', 'absent', 'late', 'excused']
                                  .map((s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(
                                            s[0].toUpperCase() + s.substring(1),
                                            style: TextStyle(
                                                color: _statusColor(s))),
                                      ))
                                  .toList(),
                              onChanged: (newStatus) async {
                                if (newStatus == null ||
                                    newStatus == r['status']) return;
                                await _api.editAttendance({
                                  'id': r['attendance_id'],
                                  'student_id': r['student_id'],
                                  'course_id': _selectedCourseId,
                                  'date': DateFormat('yyyy-MM-dd')
                                      .format(_selectedDate),
                                  'status': newStatus,
                                });
                                _loadAttendance();
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  String _fmtTime(dynamic t) {
    if (t == null) return '--:--';
    final s = t.toString();
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  Widget _summaryChip(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Column(
        children: [
          Text('$count',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: color, fontSize: 18)),
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 11)),
        ],
      ),
    );
  }
}
