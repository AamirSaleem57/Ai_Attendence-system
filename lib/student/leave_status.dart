import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class LeaveStatus extends StatefulWidget {
  const LeaveStatus({super.key});
  @override
  State<LeaveStatus> createState() => _LeaveStatusState();
}

class _LeaveStatusState extends State<LeaveStatus>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  final _auth = AuthService();
  late TabController _tabCtrl;
  int _studentId = 0;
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
    final sRes = await _api.getStudents();
    for (final s in (sRes['data'] as List? ?? [])) {
      if ((s['user_id'] is int
              ? s['user_id']
              : int.tryParse('${s['user_id']}')) ==
          userId) {
        _studentId = s['id'] is int ? s['id'] : int.tryParse('${s['id']}') ?? 0;
        break;
      }
    }

    if (_studentId > 0) {
      final res = await _api.getLeaveRequests(studentId: _studentId);
      if (res['success'] == true) _allLeaves = res['data'] ?? [];
    }

    setState(() => _loading = false);
  }

  List _filter(String status) {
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
        title: const Text('Leave Status'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: const Color(0xFFE91E63),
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
                _buildTab('pending', Colors.orange),
                _buildTab('approved', Colors.green),
                _buildTab('rejected', Colors.red),
              ],
            ),
    );
  }

  Widget _buildTab(String status, Color chipColor) {
    final leaves = _filter(status);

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

    return RefreshIndicator(
      onRefresh: _init,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: leaves.length,
        itemBuilder: (_, i) {
          final l = leaves[i];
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
                      Expanded(
                        child: Text('${l['from_date']} → ${l['to_date']}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 15)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: chipColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                            status[0].toUpperCase() + status.substring(1),
                            style: TextStyle(
                                color: chipColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(l['reason'] ?? '',
                      style: TextStyle(color: Colors.grey[700])),
                  if (l['course_name'] != null) ...[
                    const SizedBox(height: 4),
                    Text('Course: ${l['course_name']}',
                        style:
                            TextStyle(color: Colors.grey[500], fontSize: 12)),
                  ],
                  if (l['remarks'] != null && l['remarks'].isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('Remarks: ${l['remarks']}',
                          style:
                              TextStyle(color: Colors.grey[700], fontSize: 12)),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text('Submitted: ${l['created_at'] ?? ''}',
                      style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
