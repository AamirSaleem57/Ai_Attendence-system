import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../services/auth_service.dart';
import 'teacher_login.dart';

class TeacherProfile extends StatefulWidget {
  const TeacherProfile({super.key});
  @override
  State<TeacherProfile> createState() => _TeacherProfileState();
}

class _TeacherProfileState extends State<TeacherProfile> {
  final _auth = AuthService();
  String _name = '';
  String _email = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final name = await _auth.getUserName();
    final email = await _auth.getUserEmail();
    setState(() {
      _name = name ?? 'Teacher';
      _email = email ?? '';
      _loading = false;
    });
  }

  Future<void> _editName() async {
    final ctrl = TextEditingController(text: _name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Name'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () {
            if (ctrl.text.trim().isNotEmpty) {
              Navigator.pop(ctx, ctrl.text.trim());
            }
          }, child: const Text('Save')),
        ],
      ),
    );
    if (newName == null || newName == _name) return;
    try {
      final token = await _auth.getToken();
      final res = await http.put(
        Uri.parse('${_auth.baseUrl}teacher/profile'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: jsonEncode({'name': newName}),
      ).timeout(const Duration(seconds: 10));
      final result = jsonDecode(res.body) as Map<String, dynamic>;
      if (result['success'] == true) {
        setState(() => _name = newName);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name updated'), behavior: SnackBarBehavior.floating));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['detail'] ?? 'Failed to update'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Network error: $e'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
    }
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
      if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const TeacherLogin()), (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 20),
                CircleAvatar(
                  radius: 48,
                  backgroundColor: AppConfig.teacherColor.withOpacity(0.12),
                  child: Text(
                    _name.isNotEmpty ? _name[0].toUpperCase() : 'T',
                    style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: AppConfig.teacherColor),
                  ),
                ),
                const SizedBox(height: 16),
                Text(_name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppConfig.teacherColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Teacher', style: TextStyle(color: AppConfig.teacherColor, fontWeight: FontWeight.w500)),
                ),
                const SizedBox(height: 32),

                Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.email_outlined, color: AppConfig.teacherColor),
                        title: const Text('Email'),
                        subtitle: Text(_email),
                      ),
                      const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: const Icon(Icons.person_outline, color: AppConfig.teacherColor),
                        title: const Text('Name'),
                        subtitle: Text(_name),
                        trailing: const Icon(Icons.edit, color: Colors.blue, size: 20),
                        onTap: _editName,
                      ),
                    ],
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
}
