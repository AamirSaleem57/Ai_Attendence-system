import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config/app_config.dart';
import '../services/auth_service.dart';
import 'complete_student_profile.dart';
import 'complete_teacher_profile.dart';

class AcceptInvitation extends StatefulWidget {
  const AcceptInvitation({super.key});
  @override
  State<AcceptInvitation> createState() => _AcceptInvitationState();
}

class _AcceptInvitationState extends State<AcceptInvitation> {
  final _formKey = GlobalKey<FormState>();
  final _tokenCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _loading = false;
  String? _baseUrl;

  @override
  void initState() {
    super.initState();
    _baseUrl = AuthService().baseUrl;
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final body = <String, dynamic>{'token': _tokenCtrl.text.trim()};
      if (_otpCtrl.text.trim().isNotEmpty) {
        body['otp_code'] = _otpCtrl.text.trim();
      }

      final response = await http
          .post(
            Uri.parse('${_baseUrl}auth/verify-invitation'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      final result = jsonDecode(response.body) as Map<String, dynamic>;

      if (!mounted) return;
      setState(() => _loading = false);

      if (result['success'] == true) {
        final role = result['role'] ?? '';
        final token = _tokenCtrl.text.trim();

        if (role == 'student') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => CompleteStudentProfile(token: token),
            ),
          );
        } else if (role == 'teacher') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => CompleteTeacherProfile(token: token),
            ),
          );
        } else {
          _showError('Unknown role: $role');
        }
      } else {
        _showError(result['detail'] ?? result['message'] ?? 'Invalid invitation');
      }
    } catch (e) {
      setState(() => _loading = false);
      _showError('Connection error: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700, behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Accept Invitation'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.card_giftcard, size: 72, color: AppConfig.adminColor.withOpacity(0.7)),
                  const SizedBox(height: 16),
                  Text('Enter Your Invitation Code',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('Use the token or code provided by your admin.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _tokenCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Verification Token *',
                      hintText: 'Paste your invitation token',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.vpn_key_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Token is required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _otpCtrl,
                    decoration: const InputDecoration(
                      labelText: 'One-Time Code (optional)',
                      hintText: '6-digit code',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.pin_outlined),
                    ),
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _loading ? null : _verify,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppConfig.adminColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: _loading
                          ? const SizedBox(
                              width: 20, height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.arrow_forward),
                      label: Text(_loading ? 'Verifying...' : 'Continue'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}