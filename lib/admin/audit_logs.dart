import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class AuditLogs extends StatefulWidget {
  const AuditLogs({super.key});
  @override
  State<AuditLogs> createState() => _AuditLogsState();
}

class _AuditLogsState extends State<AuditLogs> {
  final _api = ApiService();
  List _logs = [];
  int _total = 0;
  final int _limit = 50;
  bool _loading = true;
  final _scrollCtrl = ScrollController();

  int _offset = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >=
              _scrollCtrl.position.maxScrollExtent - 200 &&
          _logs.length < _total) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getAuditLogs(limit: _limit, offset: _offset);
    if (res['success'] == true) {
      _logs = res['data'] ?? [];
      _total = res['total'] ?? 0;
    }
    setState(() => _loading = false);
  }

  Future<void> _loadMore() async {
    _offset += _limit;
    final res = await _api.getAuditLogs(limit: _limit, offset: _offset);
    if (res['success'] == true) {
      setState(() => _logs.addAll(res['data'] ?? []));
    }
  }

  Color _actionColor(String action) {
    final a = action.toLowerCase();
    if (a.contains('delete') || a.contains('remove')) return Colors.red;
    if (a.contains('create') || a.contains('add') || a.contains('insert')) {
      return Colors.green;
    }
    if (a.contains('update') || a.contains('edit')) return Colors.blue;
    return Colors.grey;
  }

  IconData _actionIcon(String action) {
    final a = action.toLowerCase();
    if (a.contains('delete') || a.contains('remove')) {
      return Icons.delete_outline;
    }
    if (a.contains('create') || a.contains('add') || a.contains('insert')) {
      return Icons.add_circle_outline;
    }
    if (a.contains('update') || a.contains('edit')) return Icons.edit_outlined;
    if (a.contains('login')) return Icons.login;
    if (a.contains('send') || a.contains('notification')) {
      return Icons.notifications_outlined;
    }
    return Icons.circle;
  }

  String _formatDate(String ts) {
    try {
      final dt = DateTime.parse(ts);
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return ts;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Audit Logs ($_total)'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _logs.isEmpty
              ? const Center(child: Text('No audit logs'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(8),
                    itemCount: _logs.length + (_offset < _total ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (i == _logs.length) {
                        return const Center(
                            child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator()));
                      }
                      final log = _logs[i];
                      final color = _actionColor(log['action'] ?? '');
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            vertical: 3, horizontal: 8),
                        child: ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: color.withOpacity(0.12),
                            child: Icon(_actionIcon(log['action'] ?? ''),
                                color: color, size: 18),
                          ),
                          title: Row(
                            children: [
                              Text(log['user_name'] ?? 'System',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: color,
                                      fontSize: 14)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(log['action'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                            ],
                          ),
                          subtitle: Text(
                            '${log['details'] ?? ''} • ${_formatDate(log['created_at'] ?? '')}',
                            style: TextStyle(
                                color: Colors.grey[500], fontSize: 11),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
