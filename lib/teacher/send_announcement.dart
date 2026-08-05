import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class SendAnnouncement extends StatefulWidget {
  final int? presetSectionId;
  const SendAnnouncement({super.key, this.presetSectionId});
  @override
  State<SendAnnouncement> createState() => _SendAnnouncementState();
}

class _SendAnnouncementState extends State<SendAnnouncement> {
  final _api = ApiService();
  final _titleCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  int? _selectedSectionId;
  List _allocations = [];
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final res = await _api.getSubjectAllocations();
    if (res['success'] == true) {
      _allocations = res['data'] ?? [];
    }
    if (widget.presetSectionId != null) {
      _selectedSectionId = widget.presetSectionId;
    }
    setState(() => _loading = false);
  }

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    final msg = _msgCtrl.text.trim();
    if (title.isEmpty || msg.isEmpty) {
      _showSnack('Title and message are required');
      return;
    }
    if (_selectedSectionId == null) {
      _showSnack('Please select a section');
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await _api.sendNotification({
        'title': title,
        'message': msg,
        'priority': 'medium',
        'notification_type': 'announcement',
        'target_type': 'section',
        'target_id': _selectedSectionId,
      });
      setState(() => _sending = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Announcement sent')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        _showSnack(msg);
        if (res['success'] == true) {
          _titleCtrl.clear();
          _msgCtrl.clear();
        }
      }
    } catch (e) {
      setState(() => _sending = false);
      if (mounted) _showSnack('Connection error: $e');
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Send Announcement'),
          backgroundColor: AppConfig.teacherColor,
          foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: _selectedSectionId,
                      decoration: InputDecoration(
                        labelText: 'Target Section',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.school),
                      ),
                      items: _allocations.map<DropdownMenuItem<int>>((a) {
                        final m = a as Map;
                        final label =
                            '${m['course_name'] ?? m['subject_name'] ?? 'Course'} - ${m['section_name'] ?? 'Section'}';
                        return DropdownMenuItem(
                            value: m['section_id'] as int?,
                            child:
                                Text(label, overflow: TextOverflow.ellipsis));
                      }).toList(),
                      onChanged: (v) => setState(() => _selectedSectionId = v),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                          labelText: 'Title',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.title)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _msgCtrl,
                      maxLines: 6,
                      decoration: InputDecoration(
                        labelText: 'Message',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Padding(
                            padding: EdgeInsets.only(bottom: 100),
                            child: Icon(Icons.message)),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _sending ? null : _send,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppConfig.teacherColor,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: _sending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.send),
                        label: Text(
                            _sending ? 'Sending...' : 'Post Announcement',
                            style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ]),
            ),
    );
  }
}
