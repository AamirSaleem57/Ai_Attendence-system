import 'package:ai_attendance/student/apply_leave.dart';
import 'package:ai_attendance/student/leave_status.dart';
import 'package:ai_attendance/student/my_attendance.dart';
import 'package:ai_attendance/student/student_dashboard.dart';
import 'package:ai_attendance/student/student_notifications.dart';
import 'package:ai_attendance/student/student_profile.dart';
import 'package:ai_attendance/student/student_timetable.dart';
import 'package:ai_attendance/student/view_assignments.dart';
import 'package:ai_attendance/student/view_announcements.dart';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/auth_service.dart';
import '../admin/admin_login.dart';
import '../teacher/teacher_login.dart';
import '../auth/accept_invitation.dart';

class StudentLogin extends StatefulWidget {
  const StudentLogin({super.key});
  @override
  State<StudentLogin> createState() => _StudentLoginState();
}

class _StudentLoginState extends State<StudentLogin> {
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
        _emailCtrl.text.trim(), _passCtrl.text, AppConfig.roleStudent);

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const StudentMainShell()));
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
                        color: AppConfig.studentColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(Icons.person,
                          size: logoIconSize, color: Colors.white),
                    ),
                    SizedBox(height: verticalSpacing),
                    Text(AppConfig.appName,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppConfig.studentColor,
                                )),
                    const SizedBox(height: 4),
                    Text('Student Portal',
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
                          backgroundColor: AppConfig.studentColor,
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
                            _loading ? 'Signing in...' : 'Sign In as Student',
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
                                      builder: (_) => const TeacherLogin()),
                                ),
                            child: const Text('Teacher Login')),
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

// ─── Student Main Shell ──────────────────────────────────────

class StudentMainShell extends StatefulWidget {
  const StudentMainShell({super.key});
  @override
  State<StudentMainShell> createState() => _StudentMainShellState();
}

class _StudentMainShellState extends State<StudentMainShell> {
  int _currentIndex = 0;

  final _pages = <Widget>[
    const StudentDashboard(),
    const MyAttendance(),
    const StudentTimetable(),
    const ApplyLeave(),
    const _StudentMoreMenu(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.white,
        indicatorColor: AppConfig.studentColor.withOpacity(0.12),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon:
                  Icon(Icons.dashboard, color: AppConfig.studentColor),
              label: 'Dashboard'),
          NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon:
                  Icon(Icons.calendar_month, color: AppConfig.studentColor),
              label: 'Attendance'),
          NavigationDestination(
              icon: Icon(Icons.schedule_outlined),
              selectedIcon: Icon(Icons.schedule, color: AppConfig.studentColor),
              label: 'Timetable'),
          NavigationDestination(
              icon: Icon(Icons.logout_outlined),
              selectedIcon: Icon(Icons.logout, color: AppConfig.studentColor),
              label: 'Leave'),
          NavigationDestination(
              icon: Icon(Icons.more_horiz),
              selectedIcon:
                  Icon(Icons.more_horiz, color: AppConfig.studentColor),
              label: 'More'),
        ],
      ),
    );
  }
}

class _StudentMoreMenu extends StatelessWidget {
  const _StudentMoreMenu();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('More'),
          backgroundColor: AppConfig.studentColor,
          foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _mt(
              context,
              Icons.event_note,
              'Leave Status',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const LeaveStatus()))),
          _mt(
              context,
              Icons.assignment,
              'Assignments',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ViewAssignments()))),
          _mt(
              context,
              Icons.campaign,
              'Announcements',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const ViewAnnouncements()))),
          _mt(
              context,
              Icons.notifications_outlined,
              'Notifications',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const StudentNotifications()))),
          _mt(
              context,
              Icons.person_outline,
              'My Profile',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const StudentProfile()))),
          const Divider(height: 32),
          _mt(context, Icons.logout, 'Logout', () async {
            await AuthService().logout();
            if (context.mounted) {
              Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const StudentLogin()),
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
      leading: Icon(ic, color: color ?? AppConfig.studentColor),
      title: Text(l, style: TextStyle(color: color)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ));
  }
}
