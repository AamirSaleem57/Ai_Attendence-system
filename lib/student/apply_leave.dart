import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'leave_status.dart';

class ApplyLeave extends StatefulWidget {
  const ApplyLeave({super.key});
  @override
  State<ApplyLeave> createState() => _ApplyLeaveState();
}

class _ApplyLeaveState extends State<ApplyLeave> {
  final _api = ApiService();
  final _auth = AuthService();
  final _reasonCtrl = TextEditingController();
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now();
  int _studentId = 0;
  int? _selectedCourseId;
  final List _courses = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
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
      final attRes = await _api.getAttendance(studentId: _studentId);
      if (attRes['success'] == true) {
        final records = attRes['data'] as List? ?? [];
        final seenIds = <int>{};
        for (final r in records) {
          final cid = r['course_id'] is int
              ? r['course_id']
              : int.tryParse('${r['course_id']}') ?? 0;
          if (cid > 0 && seenIds.add(cid)) {
            _courses.add({
              'id': cid,
              'name': r['course_name'] ?? '',
              'code': r['course_code'] ?? ''
            });
          }
        }
      }
    }
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _fromDate : _toDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (_reasonCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Please enter a reason'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    if (_toDate.isBefore(_fromDate)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('To date must be on or after from date'),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    if (_studentId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Student record not found'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    setState(() => _sending = true);
    try {
      final res = await _api.submitLeave(
        _fromDate,
        _toDate,
        _reasonCtrl.text.trim(),
      );
      setState(() => _sending = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Leave submitted')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg),
          backgroundColor: res['success'] == true ? Colors.green : Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
        if (res['success'] == true) {
          _reasonCtrl.clear();
          Navigator.push(
              context, MaterialPageRoute(builder: (_) => const LeaveStatus()));
        }
      }
    } catch (e) {
      setState(() => _sending = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Connection error: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd MMM yyyy');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Apply Leave'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Leave Application',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Submit a leave request for review by your teacher',
                style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 24),

            // Course
            if (_courses.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _selectedCourseId,
                decoration: InputDecoration(
                    labelText: 'Course (optional)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12))),
                items: [
                  const DropdownMenuItem(
                      value: null,
                      child:
                          Text('All Courses', overflow: TextOverflow.ellipsis)),
                  ..._courses.map((c) => DropdownMenuItem(
                      value: c['id'],
                      child: Text('${c['name']} (${c['code']})',
                          overflow: TextOverflow.ellipsis)))
                ],
                onChanged: (v) => _selectedCourseId = v,
              ),
              const SizedBox(height: 16),
            ],

            // From Date
            _dateField(
                'From Date', dateFmt.format(_fromDate), () => _pickDate(true)),
            const SizedBox(height: 12),

            // To Date
            _dateField(
                'To Date', dateFmt.format(_toDate), () => _pickDate(false)),
            const SizedBox(height: 16),

            // Reason
            TextFormField(
              controller: _reasonCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: 'Reason for Leave',
                alignLabelWithHint: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                hintText: 'Describe your reason...',
              ),
            ),
            const SizedBox(height: 24),

            // Submit
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _sending ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppConfig.studentColor,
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
                label: Text(_sending ? 'Submitting...' : 'Submit Leave Request',
                    style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateField(String label, String value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(value, style: const TextStyle(fontSize: 16)),
      ),
    );
  }
}
