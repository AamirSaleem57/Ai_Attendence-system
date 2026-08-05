import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../widgets/role_card.dart';
import '../admin/super_admin_login.dart';
import '../admin/admin_login.dart';
import '../teacher/teacher_login.dart';
import '../student/student_login.dart';

class RoleSelection extends StatelessWidget {
  const RoleSelection({super.key});

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isLandscape = mediaQuery.orientation == Orientation.landscape;

    final double topSpacing = isLandscape ? 20.0 : 60.0;
    final double logoSize = isLandscape ? 60.0 : 80.0;
    final double logoIconSize = isLandscape ? 36.0 : 48.0;
    final double verticalSpacing = isLandscape ? 12.0 : 20.0;
    final double middleSpacing = isLandscape ? 20.0 : 48.0;
    final double bottomSpacing = isLandscape ? 20.0 : 40.0;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: topSpacing),
                // Logo
                Container(
                  width: logoSize,
                  height: logoSize,
                  decoration: BoxDecoration(
                    color: AppConfig.superAdminColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(Icons.face, size: logoIconSize, color: Colors.white),
                ),
                SizedBox(height: verticalSpacing),
                Text(
                  AppConfig.appName,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Select your role to continue',
                  style: TextStyle(color: Colors.grey[600], fontSize: 16),
                ),
                SizedBox(height: middleSpacing),

                isLandscape
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: RoleCard(
                              role: 'Super Admin',
                              icon: Icons.shield,
                              color: AppConfig.superAdminColor,
                              description:
                                  'Full system access, manage admins, settings, and all modules',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SuperAdminLogin()),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RoleCard(
                              role: 'Admin',
                              icon: Icons.admin_panel_settings,
                              color: AppConfig.adminColor,
                              description:
                                  'Manage departments, teachers, timetable, subjects, and approvals',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const AdminLogin()),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RoleCard(
                              role: 'Teacher',
                              icon: Icons.school,
                              color: AppConfig.teacherColor,
                              description:
                                  'Take attendance, view classes, send notifications, and manage corrections',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const TeacherLogin()),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RoleCard(
                              role: 'Student',
                              icon: Icons.person,
                              color: AppConfig.studentColor,
                              description:
                                  'View attendance, subjects, notifications, update profile and face',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const StudentLogin()),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          RoleCard(
                            role: 'Super Admin',
                            icon: Icons.shield,
                            color: AppConfig.superAdminColor,
                            description:
                                'Full system access, manage admins, settings, and all modules',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const SuperAdminLogin()),
                            ),
                          ),
                          const SizedBox(height: 12),
                          RoleCard(
                            role: 'Admin',
                            icon: Icons.admin_panel_settings,
                            color: AppConfig.adminColor,
                            description:
                                'Manage departments, teachers, timetable, subjects, and approvals',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const AdminLogin()),
                            ),
                          ),
                          const SizedBox(height: 12),
                          RoleCard(
                            role: 'Teacher',
                            icon: Icons.school,
                            color: AppConfig.teacherColor,
                            description:
                                'Take attendance, view classes, send notifications, and manage corrections',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const TeacherLogin()),
                            ),
                          ),
                          const SizedBox(height: 12),
                          RoleCard(
                            role: 'Student',
                            icon: Icons.person,
                            color: AppConfig.studentColor,
                            description:
                                'View attendance, subjects, notifications, update profile and face',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const StudentLogin()),
                            ),
                          ),
                        ],
                      ),

                SizedBox(height: bottomSpacing),

                Text(
                  'Version ${AppConfig.appVersion}',
                  style: TextStyle(color: Colors.grey[400], fontSize: 12),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
