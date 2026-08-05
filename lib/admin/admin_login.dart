import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/auth_service.dart';
import '../teacher/teacher_login.dart';
import '../student/student_login.dart';
import '../auth/accept_invitation.dart';
import 'admin_dashboard.dart';
import 'admin_profile.dart';
import 'attendance_reports.dart';
import 'audit_logs.dart';
import 'manage_courses.dart';
import 'manage_students.dart';
import 'manage_teachers.dart';
import 'manage_timetable.dart';
import 'send_notification.dart';
import 'pending_approvals.dart';
import 'manage_admins.dart';
import 'system_settings.dart';

class AdminLogin extends StatefulWidget {
  const AdminLogin({super.key});

  @override
  State<AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<AdminLogin> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _authService = AuthService();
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

    final result = await _authService.login(
      _emailCtrl.text.trim(),
      _passCtrl.text,
      AppConfig.roleAdmin,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AdminMainShell()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Login failed'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
                        color: AppConfig.adminColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(Icons.admin_panel_settings,
                          size: logoIconSize, color: Colors.white),
                    ),
                    SizedBox(height: verticalSpacing),
                    Text(AppConfig.appName,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppConfig.adminColor,
                                )),
                    const SizedBox(height: 4),
                    Text('Admin Portal',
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
                          backgroundColor: AppConfig.adminColor,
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
                            _loading ? 'Signing in...' : 'Sign In as Admin',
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
                                  MaterialPageRoute(builder: (_) => const TeacherLogin()),
                                ),
                            child: const Text('Teacher Login')),
                        const Text(' | '),
                        TextButton(
                            onPressed: () => Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(builder: (_) => const StudentLogin()),
                                ),
                            child: const Text('Student Login')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AcceptInvitation()),
                        ),
                        icon: const Icon(Icons.card_giftcard, size: 18),
                        label: const Text('Accept Invitation'),
                        style: TextButton.styleFrom(foregroundColor: Colors.grey[700]),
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

// ─── Admin Main Shell (Bottom Navigation) ──────────────────────

class AdminMainShell extends StatefulWidget {
  const AdminMainShell({super.key});
  @override
  State<AdminMainShell> createState() => _AdminMainShellState();
}

class _AdminMainShellState extends State<AdminMainShell> {
  int _currentIndex = 0;
  String? _role;

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    final role = await AuthService().getRole();
    if (mounted) setState(() => _role = role);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: [
        const AdminDashboard(),
        const ManageStudents(),
        const ManageTeachers(),
        const AttendanceReports(),
        _MoreMenu(role: _role),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.white,
        indicatorColor: AppConfig.adminColor.withOpacity(0.12),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard, color: AppConfig.adminColor),
              label: 'Dashboard'),
          NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people, color: AppConfig.adminColor),
              label: 'Students'),
          NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.school, color: AppConfig.adminColor),
              label: 'Teachers'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart, color: AppConfig.adminColor),
              label: 'Reports'),
          NavigationDestination(
              icon: Icon(Icons.more_horiz),
              selectedIcon: Icon(Icons.more_horiz, color: AppConfig.adminColor),
              label: 'More'),
        ],
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  final String? role;
  const _MoreMenu({this.role});

  bool get _isSuperAdmin => role == AppConfig.roleSuperAdmin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(_isSuperAdmin ? 'Super Admin Options' : 'More Options'),
          backgroundColor: _isSuperAdmin ? AppConfig.superAdminColor : AppConfig.adminColor,
          foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isSuperAdmin) ...[
            _moreTile(
                context, Icons.admin_panel_settings, 'Manage Admins', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageAdmins())),
                color: AppConfig.superAdminColor),
            const Divider(height: 16),
          ],
          _moreTile(context, Icons.book, 'Manage Courses',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageCourses()))),
          _moreTile(context, Icons.schedule, 'Timetable',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageTimetable()))),
          _moreTile(context, Icons.notifications_outlined, 'Send Notification',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SendNotification()))),
          if (_isSuperAdmin)
            _moreTile(context, Icons.history, 'Audit Logs',
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuditLogs()))),
          _moreTile(context, Icons.pending_actions, 'Pending Approvals',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PendingApprovals()))),
          if (_isSuperAdmin)
            _moreTile(context, Icons.settings, 'System Settings', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SystemSettings())),
                color: AppConfig.superAdminColor),
          _moreTile(context, Icons.person_outline, 'My Profile',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminProfile()))),
          const Divider(height: 32),
          _moreTile(context, Icons.logout, 'Logout', () async {
            await AuthService().logout();
            if (context.mounted) {
              Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminLogin()),
                  (route) => false);
            }
          }, color: Colors.red),
        ],
      ),
    );
  }

  Widget _moreTile(
      BuildContext context, IconData icon, String label, VoidCallback onTap,
      {Color? color}) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color ?? AppConfig.adminColor),
        title: Text(label, style: TextStyle(color: color)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
