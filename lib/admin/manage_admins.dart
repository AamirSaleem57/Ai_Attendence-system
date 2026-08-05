import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class ManageAdmins extends StatefulWidget {
  const ManageAdmins({super.key});
  @override
  State<ManageAdmins> createState() => _ManageAdminsState();
}

class _ManageAdminsState extends State<ManageAdmins> {
  final _api = ApiService();
  bool _loading = true;
  List _admins = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getAdmins();
    if (res['success'] == true) {
      setState(() {
        _admins = res['data'] ?? [];
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final empIdCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool creating = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Create Admin'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(), prefixIcon: Icon(Icons.person)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(labelText: 'Email *', border: OutlineInputBorder(), prefixIcon: Icon(Icons.email_outlined)),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: empIdCtrl,
                  decoration: const InputDecoration(labelText: 'Employee ID *', border: OutlineInputBorder(), prefixIcon: Icon(Icons.badge)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  decoration: const InputDecoration(labelText: 'Password *', border: OutlineInputBorder(), prefixIcon: Icon(Icons.lock_outlined)),
                  obscureText: true,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: creating ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: creating
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty || empIdCtrl.text.trim().isEmpty || passCtrl.text.length < 6) {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('All fields required, password min 6 chars')));
                        return;
                      }
                      setDialogState(() => creating = true);
                      try {
                        final res = await _api.createAdmin({
                          'name': nameCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'employee_id': empIdCtrl.text.trim(),
                          'password': passCtrl.text,
                        });
                        setDialogState(() => creating = false);
                        if (!ctx.mounted) return;
                        if (res['success'] == true) {
                          Navigator.pop(ctx);
                          _load();
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Admin created'), behavior: SnackBarBehavior.floating));
                        } else {
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(res['detail'] ?? res['message'] ?? 'Failed'), backgroundColor: Colors.red));
                        }
                      } catch (e) {
                        setDialogState(() => creating = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Connection error: $e'), backgroundColor: Colors.red));
                        }
                      }
                    },
              child: creating
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Admins'),
        backgroundColor: AppConfig.superAdminColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: _showCreateDialog,
            tooltip: 'Create Admin',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _admins.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.admin_panel_settings, size: 64, color: Colors.grey[400]),
                          const SizedBox(height: 12),
                          Text('No admins found', style: TextStyle(color: Colors.grey[600])),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _admins.length,
                      itemBuilder: (_, i) {
                        final a = _admins[i];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppConfig.superAdminColor.withOpacity(0.12),
                              child: Text(
                                (a['name'] as String? ?? 'A')[0].toUpperCase(),
                                style: TextStyle(color: AppConfig.superAdminColor, fontWeight: FontWeight.bold),
                              ),
                            ),
                            title: Text(a['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w500)),
                            subtitle: Text(a['email'] ?? ''),
                            trailing: a['role'] == 'super_admin'
                                ? Chip(
                                    label: Text('SUPER', style: TextStyle(fontSize: 10, color: AppConfig.superAdminColor)),
                                    backgroundColor: AppConfig.superAdminColor.withOpacity(0.1),
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
