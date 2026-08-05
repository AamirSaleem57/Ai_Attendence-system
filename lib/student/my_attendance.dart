import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class MyAttendance extends StatefulWidget {
  const MyAttendance({super.key});
  @override
  State<MyAttendance> createState() => _MyAttendanceState();
}

class _MyAttendanceState extends State<MyAttendance>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  final _auth = AuthService();
  late TabController _tabCtrl;
  int _studentId = 0;

  // ─── By Subject tab ──────────────────────────────────
  final List _courses = [];
  int? _selectedCourseId;
  List _courseRecords = [];
  double _coursePercent = 0;
  bool _loadingCourses = true;

  // ─── By Date tab ─────────────────────────────────────
  DateTime _selectedDate = DateTime.now();
  List _dateRecords = [];
  bool _loadingDate = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _init();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final userId = await _auth.getUserId();
    final sRes = await _api.getStudents();
    for (final s in (sRes['data'] as List? ?? [])) {
      if ((s['user_id'] is int
              ? s['user_id']
              : int.tryParse('${s['user_id']}')) ==
          userId) {
        _studentId = s['id'] is int ? s['id'] : int.tryParse('${s['id']}') ?? 0;
        break;
      }
    }

    if (_studentId > 0) {
      // Get courses from attendance records
      final attRes = await _api.getAttendance(studentId: _studentId);
      if (attRes['success'] == true) {
        final records = attRes['data'] as List? ?? [];
        final seenIds = <int>{};
        for (final r in records) {
          final cid = r['course_id'] is int
              ? r['course_id']
              : int.tryParse('${r['course_id']}') ?? 0;
          if (cid > 0 && seenIds.add(cid)) {
            _courses.add({
              'id': cid,
              'name': r['course_name'] ?? '',
              'code': r['course_code'] ?? ''
            });
          }
        }
      }

      if (_courses.isNotEmpty) {
        _selectedCourseId = _courses[0]['id'];
        _loadSubjectData();
      }
    }

    setState(() => _loadingCourses = false);
  }

  Future<void> _loadSubjectData() async {
    if (_studentId == 0 || _selectedCourseId == null) return;
    setState(() => _loadingCourses = true);

    final attRes = await _api.getAttendance(studentId: _studentId);
    if (attRes['success'] == true) {
      final allRecords = attRes['data'] as List? ?? [];
      _courseRecords = allRecords.where((r) {
        final cid = r['course_id'] is int
            ? r['course_id']
            : int.tryParse('${r['course_id']}') ?? 0;
        return cid == _selectedCourseId;
      }).toList();

      final total = _courseRecords.length;
      final present = _courseRecords
          .where((r) => r['status'] == 'present' || r['status'] == 'late')
          .length;
      _coursePercent = total > 0 ? (present / total * 100) : 0;
    }

    setState(() => _loadingCourses = false);
  }

  Future<void> _loadDateData() async {
    if (_studentId == 0) return;
    setState(() => _loadingDate = true);

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final attRes = await _api.getAttendance(studentId: _studentId);
    if (attRes['success'] == true) {
      final allRecords = attRes['data'] as List? ?? [];
      _dateRecords = allRecords.where((r) => r['date'] == dateStr).toList();
    }

    setState(() => _loadingDate = false);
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Attendance'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: const Color(0xFFE91E63),
          tabs: const [
            Tab(text: 'By Subject'),
            Tab(text: 'By Date'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildSubjectTab(),
          _buildDateTab(),
        ],
      ),
    );
  }

  String _fmt(dynamic t) {
    if (t == null) return '--:--';
    final s = t.toString();
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  Widget _buildSubjectTab() {
    return _loadingCourses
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
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: _courses.map<DropdownMenuItem<int>>((c) {
                    final id = c['id'] is int
                        ? c['id'] as int
                        : int.tryParse('${c['id']}') ?? 0;
                    return DropdownMenuItem<int>(
                      value: id,
                      child: Text('${c['name']} (${c['code']})',
                          overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (int? v) {
                    _selectedCourseId = v;
                    _loadSubjectData();
                  },
                ),
              ),
              // Percentage bar
              Container(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('${_coursePercent.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color:
                              _coursePercent >= 75 ? Colors.green : Colors.red,
                        )),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _coursePercent / 100,
                        minHeight: 12,
                        backgroundColor: Colors.grey[200],
                        color: _coursePercent >= 75 ? Colors.green : Colors.red,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Overall attendance for selected course',
                        style: TextStyle(color: Colors.grey[600])),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Records
              Expanded(
                child: _courseRecords.isEmpty
                    ? Center(
                        child: Text('No records',
                            style: TextStyle(color: Colors.grey[500])))
                    : ListView.builder(
                        itemCount: _courseRecords.length,
                        itemBuilder: (_, i) {
                          final r = _courseRecords[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: _statusColor(r['status'] ?? '')
                                  .withOpacity(0.15),
                              child: Text((r['status'] ?? '?')[0].toUpperCase(),
                                  style: TextStyle(
                                      color: _statusColor(r['status'] ?? ''),
                                      fontWeight: FontWeight.bold)),
                            ),
                            title: Text(r['date'] ?? ''),
                            subtitle: Text(
                                '${_fmt(r['time_in'])} • ${r['method'] ?? ''}'),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: _statusColor(r['status'] ?? '')
                                    .withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                (r['status'] ?? '')[0].toUpperCase() +
                                    (r['status'] ?? '').substring(1),
                                style: TextStyle(
                                    color: _statusColor(r['status'] ?? ''),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
  }

  Widget _buildDateTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.grey[50],
          child: InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                _selectedDate = picked;
                _loadDateData();
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today,
                      color: AppConfig.studentColor),
                  const SizedBox(width: 12),
                  Text(DateFormat('EEEE, dd MMMM yyyy').format(_selectedDate),
                      style: const TextStyle(fontSize: 16)),
                  const Spacer(),
                  const Icon(Icons.edit_calendar, color: Colors.grey),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loadingDate
              ? const Center(child: CircularProgressIndicator())
              : _dateRecords.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.search_off,
                            size: 64, color: Colors.grey[300]),
                        const SizedBox(height: 8),
                        Text('No attendance for this date',
                            style: TextStyle(color: Colors.grey[500])),
                      ]),
                    )
                  : ListView.builder(
                      itemCount: _dateRecords.length,
                      itemBuilder: (_, i) {
                        final r = _dateRecords[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _statusColor(r['status'] ?? '')
                                .withOpacity(0.15),
                            child: Text((r['status'] ?? '?')[0].toUpperCase(),
                                style: TextStyle(
                                    color: _statusColor(r['status'] ?? ''),
                                    fontWeight: FontWeight.bold)),
                          ),
                          title: Text(r['course_name'] ?? '',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500)),
                          subtitle: Text(r['course_code'] ?? ''),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _statusColor(r['status'] ?? '')
                                  .withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              (r['status'] ?? '')[0].toUpperCase() +
                                  (r['status'] ?? '').substring(1),
                              style: TextStyle(
                                  color: _statusColor(r['status'] ?? ''),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
