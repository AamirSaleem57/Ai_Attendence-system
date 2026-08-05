import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'edit_attendance.dart';

class ViewAttendance extends StatefulWidget {
  const ViewAttendance({super.key});
  @override
  State<ViewAttendance> createState() => _ViewAttendanceState();
}

class _ViewAttendanceState extends State<ViewAttendance> {
  final _api = ApiService();
  final _auth = AuthService();
  final List _courses = [];
  List _records = [];
  int? _selectedCourseId;
  int _teacherId = 0;
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;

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
        final cid = s['course_id'] is int
            ? s['course_id']
            : int.tryParse('${s['course_id']}') ?? 0;
        if (cid > 0 && seenIds.add(cid)) {
          _courses.add({
            'id': cid,
            'name': s['course_name'] ?? '',
            'code': s['course_code'] ?? ''
          });
        }
      }
    }

    if (_courses.isNotEmpty) {
      _selectedCourseId = _courses[0]['id'];
      _loadAttendance();
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadAttendance() async {
    if (_selectedCourseId == null) return;
    setState(() => _loading = true);
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final res =
        await _api.getAttendance(courseId: _selectedCourseId, date: dateStr);
    if (res['success'] == true) {
      _records = res['data'] ?? [];
    }
    setState(() => _loading = false);
  }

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

  @override
  Widget build(BuildContext context) {
    final present = _records
        .where((r) => r['status'] == 'present' || r['status'] == 'late')
        .length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('View Attendance'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Filters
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
                            horizontal: 12, vertical: 8)),
                    items: _courses
                        .map((c) => DropdownMenuItem<int>(
                            value: c['id'] as int,
                            child: Text('${c['name']}',
                                overflow: TextOverflow.ellipsis)))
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
                        lastDate: DateTime.now());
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
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.calendar_today, size: 18),
                      const SizedBox(width: 6),
                      Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          // Summary
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              _chip('Present', present, Colors.green),
              _chip('Absent', _records.length - present, Colors.red),
              const Spacer(),
              Text('Total: ${_records.length}',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: Colors.grey[700])),
            ]),
          ),
          const Divider(height: 1),
          // List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _records.isEmpty
                    ? const Center(child: Text('No records'))
                    : ListView.builder(
                        itemCount: _records.length,
                        itemBuilder: (_, i) {
                          final r = _records[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: _statusColor(r['status'] ?? '')
                                  .withOpacity(0.15),
                              child: Text((r['status'] ?? '?')[0].toUpperCase(),
                                  style: TextStyle(
                                      color: _statusColor(r['status'] ?? ''),
                                      fontWeight: FontWeight.bold)),
                            ),
                            title: Text(r['student_name'] ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500)),
                            subtitle: Text(
                                '${r['student_code'] ?? ''} • ${_fmt(r['time_in'])}'),
                            trailing: Icon(Icons.edit,
                                color: AppConfig.teacherColor, size: 20),
                            onTap: () async {
                              final result = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => EditAttendance(record: r)),
                              );
                              if (result == true) _loadAttendance();
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  String _fmt(dynamic t) {
    if (t == null) return '--:--';
    final s = t.toString();
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  Widget _chip(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text('$label: $count',
            style: TextStyle(fontSize: 13, color: Colors.grey[700])),
      ]),
    );
  }
}
