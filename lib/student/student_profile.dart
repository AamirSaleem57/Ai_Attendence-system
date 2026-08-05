import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'face_enrollment.dart';
import 'student_login.dart';

class StudentProfile extends StatefulWidget {
  const StudentProfile({super.key});
  @override
  State<StudentProfile> createState() => _StudentProfileState();
}

class _StudentProfileState extends State<StudentProfile> {
  final _auth = AuthService();
  final _api = ApiService();
  String _name = '';
  String _email = '';
  String _studentCode = '';
  String _department = '';
  String _year = '';
  int _semester = 0;
  int _studentTableId = 0;
  int _approvedEmbeddings = 0;
  String _registrationStatus = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final name = await _auth.getUserName();
    final email = await _auth.getUserEmail();

    final userId = await _auth.getUserId();
    final sRes = await _api.getStudents();
    String code = '', dept = '', yr = '';
    int sem = 0, tableId = 0;
    int approvedEmb = 0;
    String regStatus = '';
    for (final s in (sRes['data'] as List? ?? [])) {
      if ((s['user_id'] is int ? s['user_id'] : int.tryParse('${s['user_id']}')) == userId) {
        tableId = s['id'] is int ? s['id'] : int.tryParse('${s['id']}') ?? 0;
        code = s['student_code'] ?? '';
        dept = s['department'] ?? '';
        yr = s['year'] ?? '';
        sem = s['semester'] is int ? s['semester'] : int.tryParse('${s['semester']}') ?? 0;
        approvedEmb = s['registered_embeddings_count'] ?? 0;
        regStatus = s['registration_status'] ?? '';
        break;
      }
    }

    setState(() {
      _name = name ?? 'Student';
      _email = email ?? '';
      _studentCode = code;
      _department = dept;
      _year = yr;
      _semester = sem;
      _studentTableId = tableId;
      _approvedEmbeddings = approvedEmb;
      _registrationStatus = regStatus;
      _loading = false;
    });
  }

  Future<void> _updateFace() async {
    if (_studentTableId == 0) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FaceEnrollment(
          studentId: _studentTableId,
          studentCode: _studentCode,
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), style: TextButton.styleFrom(foregroundColor: Colors.red), child: const Text('Logout')),
        ],
      ),
    );
    if (confirm == true) {
      await _auth.logout();
      if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const StudentLogin()), (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: AppConfig.studentColor.withOpacity(0.12),
                        child: Text(
                          _name.isNotEmpty ? _name[0].toUpperCase() : 'S',
                          style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: AppConfig.studentColor),
                        ),
                      ),
                      if (_registrationStatus == 'approved')
                        Positioned(
                          bottom: 0, right: 0,
                          child: Container(
                            width: 22, height: 22,
                            decoration: const BoxDecoration(
                              color: Colors.green, shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check, size: 14, color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(_name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppConfig.studentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('Student',
                      style: TextStyle(
                        color: AppConfig.studentColor,
                        fontWeight: FontWeight.w500,
                      )),
                  ),
                  if (_registrationStatus.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _statusBadge(_registrationStatus),
                  ],
                  const SizedBox(height: 32),

                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      children: [
                        _infoTile(Icons.badge_outlined, 'Student Code', _studentCode),
                        _infoTile(Icons.email_outlined, 'Email', _email),
                        _infoTile(Icons.business, 'Department', _department),
                        _infoTile(Icons.grade, 'Year', _year),
                        if (_semester > 0) _infoTile(Icons.numbers, 'Semester', '$_semester'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: ListTile(
                      leading: Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          color: AppConfig.studentColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.face, color: AppConfig.studentColor),
                      ),
                      title: const Text('Face Registration'),
                      subtitle: Text(
                        _approvedEmbeddings > 0
                            ? '$_approvedEmbeddings embeddings • Approved'
                            : _registrationStatus == 'pending_approval'
                                ? 'Awaiting admin approval'
                                : 'Not enrolled yet',
                        style: TextStyle(
                          color: _approvedEmbeddings > 0 ? Colors.green
                              : _registrationStatus == 'pending_approval' ? Colors.orange
                              : Colors.grey,
                        ),
                      ),
                      trailing: const Icon(Icons.camera_alt, color: AppConfig.studentColor),
                      onTap: _updateFace,
                    ),
                  ),
                  const SizedBox(height: 32),

                  SizedBox(
                    width: double.infinity, height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _logout,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.logout),
                      label: const Text('Logout', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _statusBadge(String status) {
    Color color;
    String label;
    switch (status) {
      case 'approved':
        color = Colors.green;
        label = 'Approved';
      case 'pending_approval':
        color = Colors.orange;
        label = 'Pending Approval';
      case 'pending_face':
        color = Colors.blue;
        label = 'Face Required';
      case 'pending_profile':
        color = Colors.grey;
        label = 'Incomplete';
      case 'rejected':
        color = Colors.red;
        label = 'Rejected';
      default:
        color = Colors.grey;
        label = status;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500)),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return ListTile(
      leading: Icon(icon, color: AppConfig.studentColor, size: 22),
      title: Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      subtitle: Text(value.isNotEmpty ? value : 'N/A', style: const TextStyle(fontSize: 15)),
    );
  }
}
