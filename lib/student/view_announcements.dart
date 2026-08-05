import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class ViewAnnouncements extends StatefulWidget {
  const ViewAnnouncements({super.key});
  @override
  State<ViewAnnouncements> createState() => _ViewAnnouncementsState();
}

class _ViewAnnouncementsState extends State<ViewAnnouncements> {
  final _api = ApiService();
  List _announcements = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getStudentAnnouncements();
    if (res['success'] == true) {
      _announcements = res['data'] ?? [];
    }
    setState(() => _loading = false);
  }

  IconData _typeIcon(String? type) {
    switch (type) {
      case 'exam': return Icons.quiz;
      case 'holiday': return Icons.celebration;
      case 'attendance_alert':
      case 'low_attendance': return Icons.warning;
      default: return Icons.campaign;
    }
  }

  Color _typeColor(String? type) {
    switch (type) {
      case 'exam': return Colors.purple;
      case 'holiday': return Colors.green;
      case 'attendance_alert':
      case 'low_attendance': return Colors.orange;
      default: return AppConfig.studentColor;
    }
  }

  String _timeAgo(String ts) {
    try {
      final dt = DateTime.parse(ts);
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return DateFormat('dd MMM').format(dt);
    } catch (_) {
      return ts;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Announcements'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _announcements.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.campaign, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 8),
                  Text('No announcements', style: TextStyle(color: Colors.grey[500])),
                ]))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _announcements.length,
                    itemBuilder: (_, i) {
                      final a = _announcements[i];
                      final type = a['notification_type'];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: _typeColor(type).withOpacity(0.15),
                                child: Icon(_typeIcon(type), color: _typeColor(type), size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(a['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                  const SizedBox(height: 2),
                                  Text('${a['sender_name'] ?? 'System'} - ${_timeAgo(a['created_at'] ?? '')}',
                                    style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                                ]),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _typeColor(type).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(type ?? 'announcement', style: TextStyle(fontSize: 11, color: _typeColor(type), fontWeight: FontWeight.w600)),
                              ),
                            ]),
                            if (a['message'] != null && a['message'].isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(a['message'], style: TextStyle(color: Colors.grey[700], height: 1.4)),
                            ],
                          ]),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
