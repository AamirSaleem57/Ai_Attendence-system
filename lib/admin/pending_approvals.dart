import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class PendingApprovals extends StatefulWidget {
  const PendingApprovals({super.key});
  @override
  State<PendingApprovals> createState() => _PendingApprovalsState();
}

class _PendingApprovalsState extends State<PendingApprovals>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late TabController _tabController;
  bool _loading = true;
  List _teachers = [];
  List _students = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getPendingApprovals();
    if (res['success'] == true) {
      setState(() {
        _teachers = (res['teachers'] as List?) ?? [];
        _students = (res['students'] as List?) ?? [];
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700),
    );
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green),
    );
  }

  Future<void> _approve(dynamic item, String role) async {
    final id = item['student_id'] ?? item['teacher_id'];
    final name = item['name'] ?? '';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve Registration'),
        content: Text('Approve $name?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        final res = await _api.approveUser(id, role);
        if (res['success'] == true) {
          _showSuccess(res['message'] ?? 'Approved successfully');
        } else {
          _showError(res['detail'] ?? res['message'] ?? 'Approval failed');
        }
      } catch (e) {
        _showError('Connection error: $e');
      }
      _load();
    }
  }

  Future<void> _reject(dynamic item, String role) async {
    final id = item['student_id'] ?? item['teacher_id'];
    final name = item['name'] ?? '';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Registration'),
        content: Text('Reject $name?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        final res = await _api.rejectUser(id, role);
        if (res['success'] == true) {
          _showSuccess(res['message'] ?? 'Rejected successfully');
        } else {
          _showError(res['detail'] ?? res['message'] ?? 'Rejection failed');
        }
      } catch (e) {
        _showError('Connection error: $e');
      }
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pending Approvals'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: [
            Tab(text: 'Students (${_students.length})'),
            Tab(text: 'Teachers (${_teachers.length})'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildList(_students, 'student'),
                _buildList(_teachers, 'teacher'),
              ],
            ),
    );
  }

  Widget _buildList(List items, String role) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text('No pending ${role}s', style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final item = items[i];
          final name = item['name'] ?? '';
          final email = item['email'] ?? '';
          final code = item['student_code'] ?? item['teacher_code'] ?? '';
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: role == 'student'
                    ? AppConfig.studentColor.withOpacity(0.12)
                    : AppConfig.teacherColor.withOpacity(0.12),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: role == 'student' ? AppConfig.studentColor : AppConfig.teacherColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
              subtitle: Text('$code • $email'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.check_circle, color: Colors.green),
                    onPressed: () => _approve(item, role),
                    tooltip: 'Approve',
                  ),
                  IconButton(
                    icon: const Icon(Icons.cancel, color: Colors.red),
                    onPressed: () => _reject(item, role),
                    tooltip: 'Reject',
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}