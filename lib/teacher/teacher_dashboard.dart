import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/stat_card.dart';
import 'start_attendance.dart';

class TeacherDashboard extends StatefulWidget {
  final VoidCallback? onSyncDone;
  const TeacherDashboard({super.key, this.onSyncDone});
  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  final _api = ApiService();
  final _auth = AuthService();
  String _teacherName = '';
  int _teacherId = 0;
  List _todaySlots = [];
  int _totalCourses = 0;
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
    if (name != null && name.isNotEmpty) _teacherName = name;

    // Get teacher record
    final tRes = await _api.getTeachers();
    final allTeachers = tRes['data'] as List? ?? [];
    final userId = await _auth.getUserId();
    Map? teacherRecord;
    for (final t in allTeachers) {
      final tuid = t['user_id'] is int ? t['user_id'] : int.tryParse('${t['user_id']}');
      if (tuid == userId) { teacherRecord = t; break; }
    }
    if (teacherRecord != null) {
      _teacherId = teacherRecord['id'] is int ? teacherRecord['id'] : int.tryParse('${teacherRecord['id']}') ?? 0;
    }

    // Today's timetable
    final today = DateFormat('EEEE').format(DateTime.now());
    final ttRes = await _api.getTimetable(teacherId: _teacherId, day: today);
    if (ttRes['success'] == true) _todaySlots = ttRes['data'] ?? [];

    // Courses count
    final courses = await _api.getCourses();
    _totalCourses = (courses['data'] as List?)?.length ?? 0;

    // Dashboard aggregation
    final dash = await _api.getTeacherDashboard();
    if (dash['success'] == true) _dashData = dash['data'] as Map? ?? {};

    if (mounted) setState(() => _loading = false);
  }

  String _tm(dynamic t) {
    if (t == null) return '';
    final s = t.toString();
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final attHist = _dashData['attendance_history'] as List? ?? [];
    final pending = _dashData['pending_requests'] as Map? ?? {};
    final unread = _dashData['unread_notifications'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: AppConfig.teacherColor,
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
                Text('${_greeting()}, $_teacherName', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('Welcome to your teaching dashboard', style: TextStyle(color: Colors.grey[600])),
                const SizedBox(height: 20),

                // Stats
                Row(children: [
                  Expanded(child: StatCard(title: "Today's Classes", value: '${_todaySlots.length}', icon: Icons.schedule, color: AppConfig.teacherColor)),
                  const SizedBox(width: 12),
                  Expanded(child: StatCard(title: 'Total Courses', value: '$_totalCourses', icon: Icons.book, color: const Color(0xFFFF6F00))),
                ]),
                const SizedBox(height: 20),

                // Pending Requests
                _sectionHeader('Pending Requests', Icons.pending_actions),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: _pendingCard('Leave', '${pending['leaves'] ?? 0}', Icons.event_note, Colors.orange)),
                  const SizedBox(width: 12),
                  Expanded(child: _pendingCard('Corrections', '${pending['corrections'] ?? 0}', Icons.edit, Colors.blue)),
                  const SizedBox(width: 12),
                  Expanded(child: _pendingCard('Notifications', '$unread', Icons.notifications, unread > 0 ? Colors.red : Colors.grey)),
                ]),
                const SizedBox(height: 20),

                // Attendance History
                _sectionHeader('Attendance History (7 days)', Icons.history),
                const SizedBox(height: 8),
                if (attHist.isEmpty)
                  _emptyMsg('No recent attendance sessions')
                else
                  ...attHist.take(5).map((a) => _attHistTile(a)),
                const SizedBox(height: 20),

                // Today's schedule
                _sectionHeader("Today's Schedule", Icons.schedule),
                const SizedBox(height: 12),
                if (_todaySlots.isEmpty)
                  _emptyMsg('No classes scheduled for today')
                else
                  ..._todaySlots.map((slot) => _timetableCard(slot)),
                const SizedBox(height: 24),
              ]),
            ),
          ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(children: [
      Icon(icon, size: 20, color: AppConfig.teacherColor),
      const SizedBox(width: 8),
      Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _pendingCard(String label, String value, IconData icon, Color color) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _attHistTile(Map a) {
    final pct = (a['percent'] as num?)?.toDouble() ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: pct >= 75 ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
          child: Text('${pct.toInt()}%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: pct >= 75 ? Colors.green : Colors.red)),
        ),
        title: Text('${a['lecture_topic'] ?? 'Lecture'}', style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
        subtitle: Text('${a['present'] ?? 0}/${a['total_students'] ?? 0} present', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
        trailing: Text(_fmtDate(a['date']), style: TextStyle(color: Colors.grey[400], fontSize: 11)),
      ),
    );
  }

  Widget _timetableCard(Map slot) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(color: AppConfig.teacherColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: Center(child: Text(_tm(slot['start_time']), style: TextStyle(color: AppConfig.teacherColor, fontWeight: FontWeight.bold, fontSize: 14))),
          ),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(slot['course_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 4),
            Text('${_tm(slot['start_time'])} - ${_tm(slot['end_time'])}  •  ${slot['room'] ?? ''}', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          ])),
          FilledButton.tonalIcon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StartAttendance())),
            icon: const Icon(Icons.camera_alt, size: 18),
            label: const Text('Start'),
            style: FilledButton.styleFrom(backgroundColor: AppConfig.teacherColor.withOpacity(0.12), foregroundColor: AppConfig.teacherColor),
          ),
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

  String _fmtDate(String? ts) {
    if (ts == null) return '';
    try { final dt = DateTime.parse(ts); return DateFormat('dd MMM').format(dt); }
    catch (_) { return ts; }
  }
}
