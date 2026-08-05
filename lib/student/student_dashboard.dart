import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});
  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  final _api = ApiService();
  final _auth = AuthService();
  String _studentName = '';
  int _studentId = 0;
  double _overallPercent = 0;
  List<Map<String, dynamic>> _subjectStats = [];
  List<String> _lowAttendanceSubjects = [];
  Map _dashData = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final name = await _auth.getUserName();
    if (name != null && name.isNotEmpty) _studentName = name;

    // Find student record
    final sRes = await _api.getStudents();
    final allStudents = sRes['data'] as List? ?? [];
    final userId = await _auth.getUserId();
    for (final s in allStudents) {
      if ((s['user_id'] is int ? s['user_id'] : int.tryParse('${s['user_id']}')) == userId) {
        _studentId = s['id'] is int ? s['id'] : int.tryParse('${s['id']}') ?? 0;
        break;
      }
    }

    if (_studentId > 0) {
      // Attendance records
      final attRes = await _api.getAttendance(studentId: _studentId);
      if (attRes['success'] == true) {
        final records = attRes['data'] as List? ?? [];
        final Map<int, Map<String, dynamic>> courses = {};
        for (final r in records) {
          final cid = r['course_id'] is int ? r['course_id'] : int.tryParse('${r['course_id']}') ?? 0;
          if (cid == 0) continue;
          if (!courses.containsKey(cid)) {
            courses[cid] = {'name': r['course_name'] ?? '', 'code': r['course_code'] ?? '', 'total': 0, 'present': 0};
          }
          courses[cid]!['total'] = (courses[cid]!['total'] as int) + 1;
          if (r['status'] == 'present' || r['status'] == 'late') {
            courses[cid]!['present'] = (courses[cid]!['present'] as int) + 1;
          }
        }
        _lowAttendanceSubjects = [];
        int totalPresent = 0, totalClasses = 0;
        _subjectStats = [];
        for (final entry in courses.entries) {
          final total = entry.value['total'] as int;
          final present = entry.value['present'] as int;
          final percent = total > 0 ? (present / total * 100) : 0.0;
          totalClasses += total;
          totalPresent += present;
          _subjectStats.add({'name': entry.value['name'], 'code': entry.value['code'], 'total': total, 'present': present, 'percent': percent});
          if (percent < 75) _lowAttendanceSubjects.add(entry.value['name'] ?? '');
        }
        _overallPercent = totalClasses > 0 ? (totalPresent / totalClasses * 100) : 0;
      }
    }

    // Dashboard aggregation
    final dash = await _api.getStudentDashboard();
    if (dash['success'] == true) _dashData = dash['data'] as Map? ?? {};

    if (mounted) setState(() => _loading = false);
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final schedule = _dashData['today_schedule'] as List? ?? [];
    final unread = _dashData['unread_notifications'] ?? 0;
    final profComp = _dashData['profile_completion'] ?? 0;
    final faceReg = _dashData['face_registration'] as Map? ?? {};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_greeting()}, $_studentName!', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('Track your attendance', style: TextStyle(color: Colors.grey[600])),
                const SizedBox(height: 20),

                // Status cards row
                Row(children: [
                  Expanded(child: _statusCard('Profile', '$profComp%', Icons.person, profComp >= 80 ? Colors.green : Colors.orange, profComp)),
                  const SizedBox(width: 8),
                  Expanded(child: _statusCard('Unread', '$unread', Icons.notifications, unread > 0 ? Colors.red : Colors.grey, null)),
                  const SizedBox(width: 8),
                  Expanded(child: _statusCard('Face', '${faceReg['approved_embeddings'] ?? 0}', Icons.face, faceReg['status'] == 'approved' ? Colors.green : Colors.orange, null)),
                ]),
                const SizedBox(height: 20),

                // Attendance circular indicator
                Center(
                  child: SizedBox(
                    width: 160, height: 160,
                    child: Stack(alignment: Alignment.center, children: [
                      PieChart(PieChartData(sections: [
                        PieChartSectionData(value: _overallPercent, color: _overallPercent >= 75 ? Colors.green : Colors.red, radius: 40, showTitle: false),
                        PieChartSectionData(value: 100 - _overallPercent, color: Colors.grey[200]!, radius: 40, showTitle: false),
                      ], sectionsSpace: 2, centerSpaceRadius: 50)),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('${_overallPercent.toStringAsFixed(1)}%', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _overallPercent >= 75 ? Colors.green : Colors.red)),
                        Text('Overall', style: TextStyle(color: Colors.grey[600], fontSize: 11)),
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),

                // Warning banner
                if (_lowAttendanceSubjects.isNotEmpty)
                  Container(
                    width: double.infinity, padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red.shade200)),
                    child: Row(children: [
                      Icon(Icons.warning_amber, color: Colors.red.shade700),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Your attendance in ${_lowAttendanceSubjects.join(", ")} is below 75%!', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w500))),
                    ]),
                  ),

                // Subject-wise
                _sectionHeader('Subject-wise Attendance', Icons.book),
                const SizedBox(height: 8),
                ..._subjectStats.map((sub) {
                  final pct = (sub['percent'] as double);
                  final isLow = pct < 75;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('${sub['name']} (${sub['code']})', style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text('${pct.toStringAsFixed(1)}%', style: TextStyle(fontWeight: FontWeight.bold, color: isLow ? Colors.red : Colors.green, fontSize: 18)),
                        ]),
                        const SizedBox(height: 8),
                        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: pct / 100, minHeight: 8, backgroundColor: Colors.grey[200], color: isLow ? Colors.red : Colors.green)),
                        const SizedBox(height: 6),
                        Text('${sub['present']} / ${sub['total']} classes', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                      ]),
                    ),
                  );
                }),
                if (_subjectStats.isEmpty) _emptyMsg('No attendance data yet'),
                const SizedBox(height: 20),

                // Today's Schedule
                _sectionHeader("Today's Schedule", Icons.schedule),
                const SizedBox(height: 8),
                if (schedule.isEmpty)
                  _emptyMsg('No classes scheduled today')
                else
                  ...schedule.map((s) => Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      leading: Container(
                        width: 48, height: 48,
                        decoration: BoxDecoration(color: AppConfig.studentColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                        child: Center(child: Text('${s['start_time'] ?? ''}', style: TextStyle(color: AppConfig.studentColor, fontWeight: FontWeight.bold, fontSize: 12))),
                      ),
                      title: Text('${s['course_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text('${s['start_time'] ?? ''} - ${s['end_time'] ?? ''}  •  Room ${s['room'] ?? ''}', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    ),
                  )),
                const SizedBox(height: 24),
              ]),
            ),
          ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(children: [
      Icon(icon, size: 20, color: AppConfig.studentColor),
      const SizedBox(width: 8),
      Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _statusCard(String label, String value, IconData icon, Color color, double? progress) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 11)),
          if (progress != null) ...[const SizedBox(height: 4),
            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: progress / 100, minHeight: 4, backgroundColor: Colors.grey[200], color: color)),
          ],
        ]),
      ),
    );
  }

  Widget _emptyMsg(String msg) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(child: Text(msg, style: TextStyle(color: Colors.grey[500], fontSize: 13))),
    );
  }
}
