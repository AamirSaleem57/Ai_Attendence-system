import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class SendExamNotice extends StatefulWidget {
  const SendExamNotice({super.key});
  @override
  State<SendExamNotice> createState() => _SendExamNoticeState();
}

class _SendExamNoticeState extends State<SendExamNotice> {
  final _api = ApiService();
  final _titleCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  int? _selectedAllocationId;
  String _examType = 'mid';
  DateTime? _examDate;
  List _allocations = [];
  bool _loading = true;
  bool _sending = false;

  final _examTypes = ['mid', 'final', 'quiz', 'practical'];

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
    setState(() => _loading = false);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 14)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 180)));
    if (picked != null) setState(() => _examDate = picked);
  }

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      _showSnack('Title is required');
      return;
    }
    if (_selectedAllocationId == null) {
      _showSnack('Please select a course');
      return;
    }
    if (_examDate == null) {
      _showSnack('Please select exam date');
      return;
    }
    setState(() => _sending = true);

    // Find section from allocation
    int? sectionId;
    for (final a in _allocations) {
      if (a['id'] == _selectedAllocationId) {
        sectionId = a['section_id'];
        break;
      }
    }

    try {
      final res = await _api.sendNotification({
        'title': 'Exam: $title',
        'message': _msgCtrl.text.isNotEmpty
            ? _msgCtrl.text.trim()
            : '${_examType.toUpperCase()} exam scheduled for ${_examDate!.day}/${_examDate!.month}/${_examDate!.year}',
        'priority': 'high',
        'notification_type': 'exam',
        'target_type': 'section',
        'target_id': sectionId,
      });
      setState(() => _sending = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Exam notice sent')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        _showSnack(msg);
        if (res['success'] == true) {
          _titleCtrl.clear();
          _msgCtrl.clear();
          setState(() => _examDate = null);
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
          title: const Text('Send Exam Notice'),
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
                      initialValue: _selectedAllocationId,
                      decoration: InputDecoration(
                        labelText: 'Course',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.book),
                      ),
                      items: _allocations.map<DropdownMenuItem<int>>((a) {
                        final m = a as Map;
                        final label =
                            '${m['course_name'] ?? m['subject_name'] ?? 'Course'} (${m['section_name'] ?? 'Section'})';
                        return DropdownMenuItem(
                            value: m['id'] as int?,
                            child:
                                Text(label, overflow: TextOverflow.ellipsis));
                      }).toList(),
                      onChanged: (v) =>
                          setState(() => _selectedAllocationId = v),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _examType,
                      decoration: InputDecoration(
                        labelText: 'Exam Type',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.quiz),
                      ),
                      items: _examTypes
                          .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(t[0].toUpperCase() + t.substring(1))))
                          .toList(),
                      onChanged: (v) => setState(() => _examType = v ?? 'mid'),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickDate,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Exam Date',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.calendar_today),
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                        ),
                        child: Text(_examDate != null
                            ? '${_examDate!.day}/${_examDate!.month}/${_examDate!.year}'
                            : 'Tap to select'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                          labelText: 'Exam Title',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.title)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _msgCtrl,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'Additional Details (optional)',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Padding(
                            padding: EdgeInsets.only(bottom: 60),
                            child: Icon(Icons.info)),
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
                            _sending ? 'Sending...' : 'Send Exam Notice',
                            style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ]),
            ),
    );
  }
}
