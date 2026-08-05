import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class TeacherNotifications extends StatefulWidget {
  const TeacherNotifications({super.key});
  @override
  State<TeacherNotifications> createState() => _TeacherNotificationsState();
}

class _TeacherNotificationsState extends State<TeacherNotifications> {
  final _api = ApiService();
  final _auth = AuthService();
  List _notifications = [];
  int _unreadCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final userId = await _auth.getUserId();
    final res = await _api.getNotifications(receiverId: userId);
    if (res['success'] == true) {
      _notifications = res['data'] ?? [];
      _unreadCount = res['unread_count'] ?? 0;
    }
    setState(() => _loading = false);
  }

  Future<void> _markRead(int id) async {
    await _api.markNotificationRead(id);
    _load();
  }

  Future<void> _markAllRead() async {
    await _api.markAllNotificationsRead();
    _load();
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
        title: Text('Notifications$_unreadCount'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
        actions: [
          if (_unreadCount > 0)
            IconButton(
              icon: const Icon(Icons.done_all),
              tooltip: 'Mark all read',
              onPressed: _markAllRead,
            ),
        ],
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _notifications.isEmpty
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.notifications_none, size: 64, color: Colors.grey[300]),
                const SizedBox(height: 8),
                Text('No notifications', style: TextStyle(color: Colors.grey[500])),
              ]),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                itemCount: _notifications.length,
                itemBuilder: (_, i) {
                  final n = _notifications[i];
                  final isRead = n['is_read'] == 1 || n['is_read'] == true;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isRead ? Colors.grey[200] : AppConfig.teacherColor.withOpacity(0.15),
                      child: Icon(
                        Icons.notifications,
                        color: isRead ? Colors.grey[400] : AppConfig.teacherColor,
                        size: 20,
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            n['title'] ?? '',
                            style: TextStyle(
                              fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (!isRead)
                          Container(width: 8, height: 8, decoration: const BoxDecoration(
                            color: AppConfig.teacherColor, shape: BoxShape.circle,
                          )),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n['message'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(_timeAgo(n['created_at'] ?? ''),
                          style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                      ],
                    ),
                    onTap: () {
                      if (!isRead) _markRead(n['id']);
                    },
                  );
                },
              ),
            ),
    );
  }
}
