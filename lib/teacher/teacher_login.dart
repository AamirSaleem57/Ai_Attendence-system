import 'package:ai_attendance/teacher/leave_requests.dart';
import 'package:ai_attendance/teacher/start_attendance.dart';
import 'package:ai_attendance/teacher/teacher_dashboard.dart';
import 'package:ai_attendance/teacher/teacher_notifications.dart';
import 'package:ai_attendance/teacher/teacher_profile.dart';
import 'package:ai_attendance/teacher/teacher_timetable.dart';
import 'package:ai_attendance/teacher/view_attendance.dart';
import 'package:ai_attendance/teacher/send_announcement.dart';
import 'package:ai_attendance/teacher/send_assignment.dart';
import 'package:ai_attendance/teacher/send_exam_notice.dart';
import 'package:ai_attendance/teacher/send_holiday.dart';
import 'package:ai_attendance/teacher/send_attendance_warning.dart';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/auth_service.dart';
import '../services/offline_attendance_db.dart';
import '../admin/admin_login.dart';
import '../student/student_login.dart';
import '../auth/accept_invitation.dart';

class TeacherLogin extends StatefulWidget {
  const TeacherLogin({super.key});
  @override
  State<TeacherLogin> createState() => _TeacherLoginState();
}

class _TeacherLoginState extends State<TeacherLogin> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _auth = AuthService();
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    final result = await _auth.login(
        _emailCtrl.text.trim(), _passCtrl.text, AppConfig.roleTeacher);

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const TeacherMainShell()));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result['message'] ?? 'Login failed'),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isLandscape = mediaQuery.orientation == Orientation.landscape;

    final double logoSize = isLandscape ? 60.0 : 90.0;
    final double logoIconSize = isLandscape ? 36.0 : 52.0;
    final double verticalSpacing = isLandscape ? 12.0 : 20.0;
    final double sectionSpacing = isLandscape ? 16.0 : 32.0;
    final double fieldSpacing = isLandscape ? 10.0 : 14.0;
    final double buttonSpacing = isLandscape ? 16.0 : 24.0;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: logoSize,
                      height: logoSize,
                      decoration: BoxDecoration(
                        color: AppConfig.teacherColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(Icons.school,
                          size: logoIconSize, color: Colors.white),
                    ),
                    SizedBox(height: verticalSpacing),
                    Text(AppConfig.appName,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppConfig.teacherColor,
                                )),
                    const SizedBox(height: 4),
                    Text('Teacher Portal',
                        style:
                            TextStyle(color: Colors.grey[600], fontSize: 15)),
                    SizedBox(height: sectionSpacing),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter email'
                          : (v.contains('@') ? null : 'Invalid email'),
                    ),
                    SizedBox(height: fieldSpacing),
                    TextFormField(
                      controller: _passCtrl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outlined),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) => (v == null || v.length < 6)
                          ? 'Min 6 characters'
                          : null,
                    ),
                    SizedBox(height: buttonSpacing),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _login,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppConfig.teacherColor,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: _loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.login),
                        label: Text(
                            _loading ? 'Signing in...' : 'Sign In as Teacher',
                            style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                            onPressed: () => Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const AdminLogin()),
                                ),
                            child: const Text('Admin Login')),
                        const Text(' | '),
                        TextButton(
                            onPressed: () => Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const StudentLogin()),
                                ),
                            child: const Text('Student Login')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const AcceptInvitation()),
                        ),
                        icon: const Icon(Icons.card_giftcard, size: 18),
                        label: const Text('Accept Invitation'),
                        style: TextButton.styleFrom(
                            foregroundColor: Colors.grey[700]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Teacher Main Shell ──────────────────────────────────────

class TeacherMainShell extends StatefulWidget {
  const TeacherMainShell({super.key});
  @override
  State<TeacherMainShell> createState() => _TeacherMainShellState();
}

class _TeacherMainShellState extends State<TeacherMainShell> {
  int _currentIndex = 0;
  int _offlineCount = 0;
  final _offlineDb = OfflineAttendanceDb();

  @override
  void initState() {
    super.initState();
    _checkOffline();
  }

  Future<void> _checkOffline() async {
    final count = await _offlineDb.getPendingSyncCount();
    if (mounted) setState(() => _offlineCount = count);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: [
        TeacherDashboard(onSyncDone: _checkOffline),
        const StartAttendance(),
        const TeacherTimetable(),
        const LeaveRequests(),
        _TeacherMoreMenu(
            offlineCount: _offlineCount, onSyncDone: _checkOffline),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) {
          setState(() => _currentIndex = i);
          _checkOffline();
        },
        backgroundColor: Colors.white,
        indicatorColor: AppConfig.teacherColor.withOpacity(0.12),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon:
                  Icon(Icons.dashboard, color: AppConfig.teacherColor),
              label: 'Dashboard'),
          const NavigationDestination(
              icon: Icon(Icons.camera_alt_outlined),
              selectedIcon:
                  Icon(Icons.camera_alt, color: AppConfig.teacherColor),
              label: 'Attendance'),
          const NavigationDestination(
              icon: Icon(Icons.schedule_outlined),
              selectedIcon: Icon(Icons.schedule, color: AppConfig.teacherColor),
              label: 'Timetable'),
          const NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon:
                  Icon(Icons.event_note, color: AppConfig.teacherColor),
              label: 'Leaves'),
          NavigationDestination(
              icon: _offlineCount > 0
                  ? Badge(
                      label: Text('$_offlineCount'),
                      child: const Icon(Icons.more_horiz),
                    )
                  : const Icon(Icons.more_horiz),
              selectedIcon: _offlineCount > 0
                  ? Badge(
                      label: Text('$_offlineCount'),
                      child: const Icon(Icons.more_horiz,
                          color: AppConfig.teacherColor),
                    )
                  : const Icon(Icons.more_horiz, color: AppConfig.teacherColor),
              label: 'More'),
        ],
      ),
    );
  }
}

class _TeacherMoreMenu extends StatelessWidget {
  final int offlineCount;
  final VoidCallback onSyncDone;
  const _TeacherMoreMenu(
      {required this.offlineCount, required this.onSyncDone});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('More'),
          backgroundColor: AppConfig.teacherColor,
          foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (offlineCount > 0)
            Card(
              color: Colors.orange.shade50,
              child: ListTile(
                leading: const Icon(Icons.sync, color: Colors.orange),
                title: Text('Sync Offline Records ($offlineCount)',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final db = OfflineAttendanceDb();
                  final result = await db.syncOfflineRecords();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(result['message'] ?? 'Sync completed'),
                      backgroundColor: result['success'] == true
                          ? Colors.green
                          : Colors.orange,
                      behavior: SnackBarBehavior.floating,
                    ));
                  }
                  onSyncDone();
                },
              ),
            ),
          _mt(
              context,
              Icons.bar_chart,
              'View Attendance',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ViewAttendance()))),
          _mt(
              context,
              Icons.campaign,
              'Send Announcement',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SendAnnouncement()))),
          _mt(
              context,
              Icons.assignment,
              'Post Assignment',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SendAssignment()))),
          _mt(
              context,
              Icons.quiz,
              'Send Exam Notice',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SendExamNotice()))),
          _mt(
              context,
              Icons.celebration,
              'Send Holiday Notice',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SendHoliday()))),
          _mt(
              context,
              Icons.warning_amber,
              'Attendance Warning',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const SendAttendanceWarning()))),
          _mt(
              context,
              Icons.notifications_outlined,
              'Notifications',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const TeacherNotifications()))),
          _mt(
              context,
              Icons.person_outline,
              'My Profile',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const TeacherProfile()))),
          const Divider(height: 32),
          _mt(context, Icons.logout, 'Logout', () async {
            await AuthService().logout();
            if (context.mounted) {
              Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const TeacherLogin()),
                  (route) => false);
            }
          }, color: Colors.red),
        ],
      ),
    );
  }

  Widget _mt(BuildContext c, IconData ic, String l, VoidCallback onTap,
      {Color? color}) {
    return Card(
        child: ListTile(
      leading: Icon(ic, color: color ?? AppConfig.teacherColor),
      title: Text(l, style: TextStyle(color: color)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ));
  }
}
