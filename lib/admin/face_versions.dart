import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class FaceVersions extends StatefulWidget {
  final int studentId;
  final String studentName;
  const FaceVersions({super.key, required this.studentId, required this.studentName});
  @override
  State<FaceVersions> createState() => _FaceVersionsState();
}

class _FaceVersionsState extends State<FaceVersions> {
  final _api = ApiService();
  bool _loading = true;
  List _versions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getFaceVersions(widget.studentId);
    if (res['success'] == true) {
      setState(() {
        _versions = (res['data'] as List?) ?? [];
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _rollback(int version) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rollback Face Data'),
        content: Text(
          'Rollback to version $version? This will delete all newer versions.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Rollback'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      final res = await _api.rollbackFace(widget.studentId, version);
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] ?? 'Rolled back'), behavior: SnackBarBehavior.floating),
        );
        _load();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['detail'] ?? 'Failed'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Face Versions: ${widget.studentName}'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _versions.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.face, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 12),
                      Text('No face data recorded', style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _versions.length,
                    itemBuilder: (_, i) {
                      final v = _versions[i];
                      final version = v['version'] ?? 0;
                      final frameCount = v['frame_count'] ?? 0;
                      final isApproved = v['is_approved'] == 1;
                      final createdAt = v['created_at'] ?? '';
                      final isLatest = i == 0;

                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isApproved
                                ? Colors.green.withOpacity(0.12)
                                : Colors.orange.withOpacity(0.12),
                            child: Icon(
                              isApproved ? Icons.check_circle : Icons.pending,
                              color: isApproved ? Colors.green : Colors.orange,
                            ),
                          ),
                          title: Text('Version $version',
                              style: TextStyle(fontWeight: FontWeight.w500, color: isLatest ? AppConfig.adminColor : null)),
                          subtitle: Text('$frameCount frames • ${isApproved ? 'Approved' : 'Pending'} • $createdAt'),
                          trailing: isApproved && !isLatest
                              ? TextButton(
                                  onPressed: () => _rollback(version),
                                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                                  child: const Text('Rollback'),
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
