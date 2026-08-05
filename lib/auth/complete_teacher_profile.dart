import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../services/auth_service.dart';

class CompleteTeacherProfile extends StatefulWidget {
  final String token;
  const CompleteTeacherProfile({super.key, required this.token});
  @override
  State<CompleteTeacherProfile> createState() => _CompleteTeacherProfileState();
}

class _CompleteTeacherProfileState extends State<CompleteTeacherProfile> {
  final _formKey = GlobalKey<FormState>();
  final _auth = AuthService();

  final _nameCtrl = TextEditingController();
  final _teacherCodeCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _qualificationCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  DateTime? _joiningDate;
  bool _loading = false;

  List<Map<String, dynamic>> _departments = [];
  bool _academicLoading = true;
  int? _selectedDepartmentId;

  @override
  void initState() {
    super.initState();
    _fetchDepartments();
  }

  Future<void> _fetchDepartments() async {
    try {
      final res = await http
          .get(Uri.parse('${_auth.baseUrl}academic/departments'))
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body) as List;
      if (!mounted) return;
      setState(() {
        _departments = data.cast<Map<String, dynamic>>();
        _academicLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _academicLoading = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _teacherCodeCtrl.dispose();
    _phoneCtrl.dispose();
    _qualificationCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _joiningDate = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    final body = {
      'token': widget.token,
      'password': _passwordCtrl.text,
      'name': _nameCtrl.text.trim(),
      'teacher_code': _teacherCodeCtrl.text.trim(),
      'department_id': _selectedDepartmentId,
      'qualification': _qualificationCtrl.text.trim().isNotEmpty
          ? _qualificationCtrl.text.trim()
          : null,
      'joining_date': _joiningDate?.toIso8601String().split('T')[0],
      'phone': _phoneCtrl.text.trim(),
    };

    try {
      final response = await http
          .post(
            Uri.parse('${_auth.baseUrl}auth/complete-teacher-registration'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      final result = jsonDecode(response.body) as Map<String, dynamic>;

      if (!mounted) return;
      setState(() => _loading = false);

      if (result['success'] == true) {
        if (!mounted) return;
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title:
                const Icon(Icons.check_circle, color: Colors.green, size: 56),
            content: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Registration Submitted!',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                SizedBox(height: 8),
                Text(
                    'Your profile has been registered. Awaiting Admin Approval.'),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pushNamedAndRemoveUntil(
                      ctx, '/role_selection', (route) => false);
                },
                child: const Text('Go to Login'),
              ),
            ],
          ),
        );
      } else {
        _showError(
            result['detail'] ?? result['message'] ?? 'Registration failed');
      }
    } catch (e) {
      setState(() => _loading = false);
      _showError('Connection error: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Teacher Profile'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Create your teacher profile',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('Fill in your details to complete registration.',
                  style: TextStyle(color: Colors.grey[600])),
              const SizedBox(height: 24),
              _section('Account'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Create Password *',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock_outlined)),
                validator: (v) =>
                    (v == null || v.length < 6) ? 'Min 6 characters' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmPasswordCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Confirm Password *',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock_outlined)),
                validator: (v) =>
                    v != _passwordCtrl.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: 20),
              _section('Personal Information'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'Full Name *',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person)),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'Phone Number *',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.phone)),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 20),
              _section('Department'),
              const SizedBox(height: 8),
              _academicLoading
                  ? const LinearProgressIndicator()
                  : DropdownButtonFormField<int>(
                      initialValue: _selectedDepartmentId,
                      decoration: const InputDecoration(
                          labelText: 'Department *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.business)),
                      items: _departments
                          .map((d) => DropdownMenuItem(
                              value: d['id'] as int,
                              child: Text(d['name'] ?? '')))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedDepartmentId = v),
                      validator: (v) =>
                          v == null ? 'Select a department' : null,
                    ),
              const SizedBox(height: 20),
              _section('Professional Information'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _teacherCodeCtrl,
                decoration: const InputDecoration(
                    labelText: 'Teacher/Employee ID *',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.badge)),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _qualificationCtrl,
                decoration: const InputDecoration(
                    labelText: 'Qualification (optional)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.school)),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                      labelText: 'Joining Date (optional)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.calendar_today)),
                  child: Text(_joiningDate != null
                      ? '${_joiningDate!.day}/${_joiningDate!.month}/${_joiningDate!.year}'
                      : 'Tap to select'),
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: _loading ? null : _submit,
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
                      : const Icon(Icons.check),
                  label: Text(_loading ? 'Saving...' : 'Submit Registration'),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title) {
    return Text(title,
        style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppConfig.teacherColor));
  }
}
