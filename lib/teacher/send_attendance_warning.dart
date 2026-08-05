import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class SendAttendanceWarning extends StatefulWidget {
  const SendAttendanceWarning({super.key});
  @override
  State<SendAttendanceWarning> createState() => _SendAttendanceWarningState();
}

class _SendAttendanceWarningState extends State<SendAttendanceWarning> {
  final _api = ApiService();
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
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final res = await _api.getSubjectAllocations();
    if (res['success'] == true) {
      _allocations = res['data'] ?? [];
    }
    setState(() => _loading = false);
  }

  Future<void> _send() async {
    if (_selectedSectionId == null) {
      _showSnack('Please select a section');
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await _api.sendNotification({
        'title': 'Attendance Warning',
        'message': _msgCtrl.text.isNotEmpty
            ? _msgCtrl.text.trim()
            : 'Your attendance is below the minimum required threshold. Please improve attendance to avoid course penalties.',
        'priority': 'high',
        'notification_type': 'attendance_alert',
        'target_type': 'section',
        'target_id': _selectedSectionId,
      });
      setState(() => _sending = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Warning sent')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        _showSnack(msg);
        if (res['success'] == true) _msgCtrl.clear();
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
          title: const Text('Send Attendance Warning'),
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
                        prefixIcon: const Icon(Icons.warning_amber),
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
                      controller: _msgCtrl,
                      maxLines: 6,
                      decoration: InputDecoration(
                        labelText: 'Warning Message (optional)',
                        alignLabelWithHint: true,
                        hintText:
                            'Your attendance is below the minimum required threshold...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Padding(
                            padding: EdgeInsets.only(bottom: 100),
                            child: Icon(Icons.warning)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(children: [
                        Icon(Icons.info_outline, color: Colors.orange[700]),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(
                                'This will send a high-priority attendance warning to all students in the selected section.',
                                style: TextStyle(
                                    color: Colors.orange[800], fontSize: 13))),
                      ]),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _sending ? null : _send,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.orange[700],
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: _sending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.warning),
                        label: Text(_sending ? 'Sending...' : 'Send Warning',
                            style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ]),
            ),
    );
  }
}
