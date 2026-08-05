import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class EditAttendance extends StatefulWidget {
  final Map<String, dynamic> record;
  const EditAttendance({super.key, required this.record});

  @override
  State<EditAttendance> createState() => _EditAttendanceState();
}

class _EditAttendanceState extends State<EditAttendance> {
  final _api = ApiService();
  late String _status;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.record['status'] ?? 'absent';
  }

  final _statuses = ['present', 'absent', 'late', 'excused'];
  final _colors = [Colors.green, Colors.red, Colors.orange, Colors.blue];

  Future<void> _save() async {
    setState(() => _saving = true);
    final attId = widget.record['attendance_id'] ?? widget.record['id'] ?? 0;
    final body = <String, dynamic>{'status': _status};

    if (attId > 0) {
      body['id'] = attId;
    } else {
      body['id'] = 0;
      body['student_id'] = widget.record['student_id'] ?? 0;
      body['course_id'] = widget.record['course_id'] ?? 0;
      body['date'] = widget.record['date'] ?? DateTime.now().toString().split(' ')[0];
    }

    try {
      final res = await _api.editAttendance(body);
      setState(() => _saving = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Updated')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg),
          backgroundColor: res['success'] == true ? Colors.green : Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
        if (res['success'] == true) Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _saving = false);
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
    final r = widget.record;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Attendance'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Student', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(r['student_name'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    Text('Course', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(r['course_name'] ?? r['course_code'] ?? '', style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 16),
                    Text('Date', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(r['date'] ?? '', style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 16),
                    Text('Roll No', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(r['student_code'] ?? '', style: const TextStyle(fontSize: 16)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text('Change Status', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),

            // Status radio chips
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: List.generate(_statuses.length, (i) {
                final isSelected = _status == _statuses[i];
                return ChoiceChip(
                  label: Text(_statuses[i][0].toUpperCase() + _statuses[i].substring(1)),
                  selected: isSelected,
                  selectedColor: _colors[i].withOpacity(0.2),
                  backgroundColor: Colors.grey[100],
                  labelStyle: TextStyle(color: isSelected ? _colors[i] : Colors.grey[700], fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                  onSelected: (_) => setState(() => _status = _statuses[i]),
                );
              }),
            ),
            const Spacer(),

            SizedBox(
              width: double.infinity, height: 50,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppConfig.teacherColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save),
                label: Text(_saving ? 'Saving...' : 'Save Changes', style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
