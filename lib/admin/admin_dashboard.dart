import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/stat_card.dart';
import 'invite_user.dart';
import 'pending_approvals.dart';
import 'attendance_reports.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _api = ApiService();
  final _auth = AuthService();
  String _adminName = 'Admin';
  Map _data = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final name = await _auth.getUserName();
    if (name != null && name.isNotEmpty) _adminName = name;

    final res = await _api.getAdminDashboard();
    if (res['success'] == true) {
      _data = res['data'] as Map? ?? {};
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _setupVivaData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.auto_awesome, color: Colors.amber),
            SizedBox(width: 8),
            Text('Setup Viva Demo Data'),
          ],
        ),
        content: const Text(
          'This will purge existing mock data and generate full departments, programs, '
          'course catalogs, mock teacher and student accounts (default password is student123/teacher123), '
          'class schedules, leaves, and 15 days of historical attendance logs for presentation.\n\n'
          'Would you like to proceed?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style:
                FilledButton.styleFrom(backgroundColor: AppConfig.adminColor),
            child: const Text('Generate'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _loading = true);
      try {
        final res = await _api.generateMockData();
        if (res['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text(res['message'] ?? 'Mock data generated successfully!'),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text(res['detail'] ?? res['message'] ?? 'Generation failed'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final counts = _data['counts'] as Map? ?? {};
    final live = _data['live_attendance'] as Map? ?? {};
    final trend = _data['monthly_trend'] as List? ?? [];
    final lowAtt = _data['low_attendance_students'] as List? ?? [];
    final teacherAct = _data['teacher_activity'] as List? ?? [];
    final aiStats = _data['ai_stats'] as Map? ?? {};
    final inactive = _data['inactive_students'] as List? ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome, color: Colors.amberAccent),
            tooltip: 'Setup Viva Demo Data',
            onPressed: _setupVivaData,
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Welcome, $_adminName',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('Here is your attendance summary',
                          style: TextStyle(color: Colors.grey[600])),
                      const SizedBox(height: 20),

                      // Counts row
                      Row(children: [
                        Expanded(
                            child: StatCard(
                                title: 'Students',
                                value: '${counts['students'] ?? 0}',
                                icon: Icons.people,
                                color: AppConfig.adminColor)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: StatCard(
                                title: 'Teachers',
                                value: '${counts['teachers'] ?? 0}',
                                icon: Icons.school,
                                color: AppConfig.teacherColor)),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: StatCard(
                                title: 'Courses',
                                value: '${counts['courses'] ?? 0}',
                                icon: Icons.book,
                                color: const Color(0xFFE67E22))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: StatCard(
                                title: "Today's %",
                                value: '${live['today_percent'] ?? 0}%',
                                icon: Icons.trending_up,
                                color: const Color(0xFF27AE60))),
                      ]),
                      const SizedBox(height: 20),

                      // Live Attendance
                      _sectionHeader('Live Attendance', Icons.wifi_tethering),
                      const SizedBox(height: 8),
                      Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            _liveDot((live['open_sessions'] as int? ?? 0) > 0),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(
                                      '${live['open_sessions'] ?? 0} Open Sessions',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15)),
                                  Text(
                                      '${live['today_present'] ?? 0} present / ${live['today_absent'] ?? 0} absent today',
                                      style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 13)),
                                ])),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Daily/Monthly Reports block
                      _sectionHeader(
                          'Attendance Trends (30 days)', Icons.bar_chart),
                      const SizedBox(height: 8),
                      _trendChart(trend),
                      const SizedBox(height: 20),

                      // Low Attendance Students
                      _sectionHeader('Low Attendance Students (<75%)',
                          Icons.warning_amber),
                      const SizedBox(height: 8),
                      if (lowAtt.isEmpty)
                        _emptyMsg('No students below threshold')
                      else
                        ...lowAtt.take(5).map((s) => _studentTile(s)),
                      if (lowAtt.length > 5)
                        TextButton(
                            onPressed: () {},
                            child: Text('Show all ${lowAtt.length}...')),
                      const SizedBox(height: 20),

                      // Teacher Activity
                      _sectionHeader('Recent Teacher Activity', Icons.people),
                      const SizedBox(height: 8),
                      if (teacherAct.isEmpty)
                        _emptyMsg('No teacher activity this week')
                      else
                        ...teacherAct.take(5).map((a) => _activityTile(a)),
                      const SizedBox(height: 20),

                      // AI Statistics
                      _sectionHeader(
                          'AI Recognition Stats', Icons.auto_fix_high),
                      const SizedBox(height: 8),
                      Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(children: [
                            _aiRow(
                                'Total Recognitions',
                                '${aiStats['total_recognitions'] ?? 0}',
                                Icons.face,
                                Colors.blue),
                            const Divider(height: 20),
                            _aiRow('Accuracy', '${aiStats['accuracy'] ?? 0}%',
                                Icons.check_circle, Colors.green),
                            const Divider(height: 20),
                            _aiRow(
                                'High Confidence',
                                '${aiStats['high_confidence'] ?? 0} (${aiStats['high_conf_percent'] ?? 0}%)',
                                Icons.verified,
                                Colors.teal),
                            const Divider(height: 20),
                            _aiRow(
                                'Low/Med Confidence',
                                '${(aiStats['low_confidence'] ?? 0) + (aiStats['medium_confidence'] ?? 0)}',
                                Icons.help,
                                Colors.orange),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Inactive Students
                      _sectionHeader('Inactive Students (14d no attendance)',
                          Icons.person_off),
                      const SizedBox(height: 8),
                      if (inactive.isEmpty)
                        _emptyMsg('All students active')
                      else
                        ...inactive.take(5).map((s) => _studentTile(s)),
                      if (inactive.length > 5)
                        TextButton(
                            onPressed: () {},
                            child: Text('Show all ${inactive.length}...')),
                      const SizedBox(height: 20),

                      // Quick actions
                      _sectionHeader('Quick Actions', Icons.flash_on),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: _actionBtn(
                                context,
                                'Invite User',
                                Icons.send,
                                AppConfig.adminColor,
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => const InviteUser())))),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _actionBtn(
                                context,
                                'Pending\nApprovals',
                                Icons.pending_actions,
                                AppConfig.studentColor,
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const PendingApprovals())))),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _actionBtn(
                                context,
                                'Reports',
                                Icons.bar_chart,
                                const Color(0xFFE67E22),
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const AttendanceReports())))),
                      ]),
                      const SizedBox(height: 24),
                    ]),
              ),
            ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(children: [
      Icon(icon, size: 20, color: AppConfig.adminColor),
      const SizedBox(width: 8),
      Text(title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _liveDot(bool active) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? Colors.green : Colors.grey[300],
        boxShadow: active
            ? [BoxShadow(color: Colors.green.withOpacity(0.5), blurRadius: 8)]
            : null,
      ),
    );
  }

  Widget _trendChart(List trend) {
    if (trend.isEmpty) return _emptyMsg('No trend data');
    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: trend.length,
        itemBuilder: (_, i) {
          final d = trend[i];
          final pct = (d['percent'] as num?)?.toDouble() ?? 0;
          final dateStr = d['date']?.toString() ?? '';
          final day = dateStr.length >= 10 ? dateStr.substring(8, 10) : dateStr;
          return Container(
            width: 36,
            margin: const EdgeInsets.only(right: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('${pct.toInt()}%',
                    style: const TextStyle(fontSize: 8, color: Colors.grey)),
                const SizedBox(height: 2),
                Container(
                  height: pct * 0.6,
                  decoration: BoxDecoration(
                    color: pct >= 75
                        ? Colors.green.withOpacity(0.6)
                        : Colors.red.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Text(day,
                    style: const TextStyle(fontSize: 8, color: Colors.grey)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _studentTile(Map s) {
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        leading: CircleAvatar(
            radius: 16,
            child: Text('${s['roll_number'] ?? ''}',
                style: const TextStyle(fontSize: 10))),
        title: Text('${s['name'] ?? 'Unknown'}',
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
        subtitle: Text(
            '${s['present'] ?? 0}/${s['total'] ?? 0} - ${s['percent'] ?? 0}%',
            style: const TextStyle(fontSize: 12)),
        trailing: Text('${s['percent'] ?? 0}%',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: ((s['percent'] as num?)?.toDouble() ?? 0) < 75
                    ? Colors.red
                    : Colors.green)),
      ),
    );
  }

  Widget _activityTile(Map a) {
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        leading: CircleAvatar(
            radius: 16,
            child: Icon(Icons.person, size: 18, color: AppConfig.teacherColor)),
        title: Text('${a['teacher_name'] ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
        subtitle: Text('${a['action'] ?? ''}',
            style: TextStyle(color: Colors.grey[600], fontSize: 12)),
        trailing: Text(_fmt(a['created_at']),
            style: TextStyle(color: Colors.grey[400], fontSize: 11)),
      ),
    );
  }

  Widget _aiRow(String label, String value, IconData icon, Color color) {
    return Row(children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
      Text(value,
          style: TextStyle(
              fontWeight: FontWeight.bold, color: color, fontSize: 14)),
    ]);
  }

  Widget _emptyMsg(String msg) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
          child: Text(msg,
              style: TextStyle(color: Colors.grey[500], fontSize: 13))),
    );
  }

  Widget _actionBtn(
      BuildContext c, String l, IconData ic, Color color, VoidCallback onTap) {
    return Material(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(children: [
            Icon(ic, color: color, size: 28),
            const SizedBox(height: 6),
            Text(l,
                style: TextStyle(
                    color: color, fontSize: 12, fontWeight: FontWeight.w500),
                textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }

  String _fmt(String? ts) {
    if (ts == null) return '';
    try {
      final dt = DateTime.parse(ts);
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return ts;
    }
  }
}
