import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class LeaveRequests extends StatefulWidget {
  const LeaveRequests({super.key});
  @override
  State<LeaveRequests> createState() => _LeaveRequestsState();
}

class _LeaveRequestsState extends State<LeaveRequests>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  final _auth = AuthService();
  late TabController _tabCtrl;
  int _teacherId = 0;
  List _allLeaves = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _init();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() => _loading = true);
    final userId = await _auth.getUserId();
    final tRes = await _api.getTeachers();
    for (final t in (tRes['data'] as List? ?? [])) {
      if ((t['user_id'] is int
              ? t['user_id']
              : int.tryParse('${t['user_id']}')) ==
          userId) {
        _teacherId = t['id'] is int ? t['id'] : int.tryParse('${t['id']}') ?? 0;
        break;
      }
    }
    await _loadLeaves();
  }

  Future<void> _loadLeaves() async {
    final res = await _api.getLeaveRequests(teacherId: _teacherId);
    if (res['success'] == true) _allLeaves = res['data'] ?? [];
    setState(() => _loading = false);
  }

  Future<void> _updateStatus(int leaveId, String status) async {
    try {
      final res = await _api.updateLeave({
        'id': leaveId,
        'status': status,
        'remarks':
            status == 'approved' ? 'Approved by teacher' : 'Rejected by teacher',
      });
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Updated')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg),
          backgroundColor: res['success'] == true
              ? Colors.green
              : Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Connection error: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
    _loadLeaves();
  }

  List _filteredLeaves(String status) {
    if (status == 'pending')
      return _allLeaves.where((l) => l['status'] == 'pending').toList();
    if (status == 'approved')
      return _allLeaves.where((l) => l['status'] == 'approved').toList();
    return _allLeaves.where((l) => l['status'] == 'rejected').toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Leave Requests'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: const Color(0xFFFF6F00),
          tabs: const [
            Tab(text: 'Pending'),
            Tab(text: 'Approved'),
            Tab(text: 'Rejected'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildTab('pending'),
                _buildTab('approved'),
                _buildTab('rejected'),
              ],
            ),
    );
  }

  Widget _buildTab(String status) {
    final leaves = _filteredLeaves(status);

    if (leaves.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.inbox, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 8),
          Text('No $status requests',
              style: TextStyle(color: Colors.grey[500])),
        ]),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: leaves.length,
      itemBuilder: (_, i) {
        final l = leaves[i];
        final statusColor = l['status'] == 'pending'
            ? Colors.orange
            : l['status'] == 'approved'
                ? Colors.green
                : Colors.red;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppConfig.teacherColor.withOpacity(0.12),
                      radius: 20,
                      child: Text(
                        (l['student_name'] ?? '?')[0].toUpperCase(),
                        style: TextStyle(
                            color: AppConfig.teacherColor,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l['student_name'] ?? '',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 16)),
                          Text(l['student_code'] ?? '',
                              style: TextStyle(
                                  color: Colors.grey[600], fontSize: 12)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        l['status'][0].toUpperCase() + l['status'].substring(1),
                        style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('${l['from_date']} → ${l['to_date']}',
                    style: TextStyle(
                        color: Colors.grey[700], fontWeight: FontWeight.w500)),
                const SizedBox(height: 6),
                Text(l['reason'] ?? '',
                    style: TextStyle(color: Colors.grey[600])),
                if (l['course_name'] != null) ...[
                  const SizedBox(height: 4),
                  Text('Course: ${l['course_name']}',
                      style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ],
                if (l['status'] == 'pending') ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _updateStatus(l['id'], 'rejected'),
                        icon: const Icon(Icons.close, size: 18),
                        label: const Text('Reject'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: () => _updateStatus(l['id'], 'approved'),
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Approve'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.green,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
