import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config/app_config.dart';
import 'providers/auth_provider.dart';
import 'services/theme_service.dart';
import 'services/localization_service.dart';
import 'core/feature_flag.dart';
import 'core/plugin_registry.dart';
import 'auth/role_selection.dart';
import 'auth/accept_invitation.dart';
import 'auth/complete_student_profile.dart';
import 'auth/complete_teacher_profile.dart';
import 'student/face_enrollment.dart';
import 'admin/admin_login.dart';
import 'teacher/teacher_login.dart';
import 'student/student_login.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final isLoggedIn = prefs.getBool(AppConfig.prefIsLoggedIn) ?? false;
  final savedRole = prefs.getString(AppConfig.prefUserRole);
  final savedToken = prefs.getString('auth_token');

  // Auto-logout if token is missing but isLoggedIn is true
  final validSession = isLoggedIn && savedToken != null && savedToken.isNotEmpty && savedRole != null;

  // Load persisted preferences for theme & locale
  final themeService = ThemeService();
  await themeService.load();
  final localeService = LocalizationService();
  await localeService.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider.value(value: themeService),
        ChangeNotifierProvider.value(value: localeService),
      ],
      child: MyApp(validSession: validSession, savedRole: savedRole),
    ),
  );
}

class MyApp extends StatelessWidget {
  final bool validSession;
  final String? savedRole;
  const MyApp({super.key, required this.validSession, this.savedRole});

  @override
  Widget build(BuildContext context) {
    final themeService = Provider.of<ThemeService>(context);
    final localeService = Provider.of<LocalizationService>(context);

    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeService.lightTheme,
      darkTheme: ThemeService.darkTheme,
      themeMode: themeService.mode,
      locale: localeService.locale,
      supportedLocales: LocalizationService.supportedLocales,
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supported) {
        if (!FeatureFlags.localization) return const Locale('en');
        for (final s in supported) {
          if (s.languageCode == locale?.languageCode) return s;
        }
        return const Locale('en');
      },
      initialRoute: '/',
      routes: {
        '/': (_) => _getHome(),
        '/role_selection': (_) => const RoleSelection(),
        '/accept_invitation': (_) => const AcceptInvitation(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/complete_student_profile') {
          final token = settings.arguments as String;
          return MaterialPageRoute(
            builder: (_) => CompleteStudentProfile(token: token),
          );
        }
        if (settings.name == '/complete_teacher_profile') {
          final token = settings.arguments as String;
          return MaterialPageRoute(
            builder: (_) => CompleteTeacherProfile(token: token),
          );
        }
        if (settings.name == '/face_enrollment') {
          final args = settings.arguments as Map<String, dynamic>;
          return MaterialPageRoute(
            builder: (_) => FaceEnrollment(
              studentId: args['student_id'] as int,
              studentCode: args['student_code'] as String,
            ),
          );
        }
        // Check plugin registry for dynamic routes
        final pluginBuilder = PluginRegistry.getBuilder(settings.name ?? '');
        if (pluginBuilder != null) {
          return MaterialPageRoute(builder: pluginBuilder);
        }
        return MaterialPageRoute(builder: (_) => _getHome());
      },
    );
  }

  Widget _getHome() {
    if (!validSession) {
      return const RoleSelection();
    }
    switch (savedRole) {
      case AppConfig.roleSuperAdmin:
      case AppConfig.roleAdmin:
        return const AdminMainShell();
      case AppConfig.roleTeacher:
        return const TeacherMainShell();
      case AppConfig.roleStudent:
        return const StudentMainShell();
      default:
        return const RoleSelection();
    }
  }
}
