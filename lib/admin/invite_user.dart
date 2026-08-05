import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class InviteUser extends StatefulWidget {
  const InviteUser({super.key});
  @override
  State<InviteUser> createState() => _InviteUserState();
}

class _InviteUserState extends State<InviteUser> {
  final _formKey = GlobalKey<FormState>();
  final _contactCtrl = TextEditingController();
  final _api = ApiService();
  String _selectedRole = 'student';
  bool _loading = false;
  Map<String, dynamic>? _result;

  @override
  void dispose() {
    _contactCtrl.dispose();
    super.dispose();
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700),
    );
  }

  Future<void> _invite() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final res = await _api.inviteUser(_contactCtrl.text.trim(), _selectedRole);
      setState(() {
        _loading = false;
        _result = res;
      });
    } catch (e) {
      setState(() => _loading = false);
      _showError('Connection error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Invite User'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Send an invitation link or code',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text('The invited user will complete their own profile.',
                  style: TextStyle(color: Colors.grey[600])),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                initialValue: _selectedRole,
                decoration: const InputDecoration(
                  labelText: 'Role',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                items: const [
                  DropdownMenuItem(value: 'student', child: Text('Student')),
                  DropdownMenuItem(value: 'teacher', child: Text('Teacher')),
                ],
                onChanged: (v) =>
                    setState(() => _selectedRole = v ?? 'student'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _contactCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Address or Phone Number',
                  hintText: 'e.g. student@example.com',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: _loading ? null : _invite,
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
                      : const Icon(Icons.send),
                  label: Text(_loading ? 'Sending...' : 'Send Invitation'),
                ),
              ),
              if (_result != null) ...[
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _result!['success'] == true
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _result!['success'] == true
                          ? Colors.green
                          : Colors.red,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _result!['success'] == true
                            ? 'Invitation Created'
                            : 'Failed',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _result!['success'] == true
                              ? Colors.green.shade800
                              : Colors.red.shade800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_result!['success'] == true) ...[
                        if (_result!['token'] != null)
                          _copyField('Verification Token', _result!['token']),
                        const SizedBox(height: 8),
                        if (_result!['otp_code'] != null)
                          _copyField(
                              'One-Time Code', _result!['otp_code'].toString()),
                        const SizedBox(height: 8),
                        Text(
                          'Share these credentials with the user. '
                          'They will enter them in the "Accept Invitation" screen.',
                          style:
                              TextStyle(color: Colors.grey[600], fontSize: 12),
                        ),
                      ] else ...[
                        Text(
                          _result!['detail'] ??
                              _result!['message'] ??
                              'An unknown error occurred',
                          style: TextStyle(
                              color: Colors.red.shade700, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _copyField(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.copy, size: 20),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text('$label copied'),
                  behavior: SnackBarBehavior.floating),
            );
          },
        ),
      ],
    );
  }
}
