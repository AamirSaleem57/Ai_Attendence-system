import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class ViewAssignments extends StatefulWidget {
  const ViewAssignments({super.key});
  @override
  State<ViewAssignments> createState() => _ViewAssignmentsState();
}

class _ViewAssignmentsState extends State<ViewAssignments> {
  final _api = ApiService();
  List _assignments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getStudentAssignments();
    if (res['success'] == true) {
      _assignments = res['data'] ?? [];
    }
    setState(() => _loading = false);
  }

  Future<void> _submit(int assignmentId) async {
    final result = await FilePicker.pickFiles();
    if (result == null || result.files.single.path == null) return;
    final file = File(result.files.single.path!);
    final bytes = await file.readAsBytes();
    final b64 = base64Encode(bytes);
    final fName = result.files.single.name;

    if (!mounted) return;
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));

    final res = await _api.submitAssignment(assignmentId: assignmentId, fileBase64: b64, fileName: fName);
    if (mounted) Navigator.pop(context);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res['message'] ?? (res['success'] == true ? 'Submitted' : 'Failed')),
        backgroundColor: res['success'] == true ? Colors.green : Colors.red,
        behavior: SnackBarBehavior.floating,
      ));
      if (res['success'] == true) _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assignments'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _assignments.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.assignment, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 8),
                  Text('No assignments', style: TextStyle(color: Colors.grey[500])),
                ]))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _assignments.length,
                    itemBuilder: (_, i) {
                      final a = _assignments[i];
                      final dueDate = a['due_date'] != null ? DateTime.parse(a['due_date']) : null;
                      final isOverdue = dueDate != null && dueDate.isBefore(DateTime.now()) && a['submitted'] != true;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(a['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: a['submitted'] == true ? Colors.green.withOpacity(0.1) : isOverdue ? Colors.red.withOpacity(0.1) : Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  a['submitted'] == true ? 'Submitted' : isOverdue ? 'Overdue' : 'Pending',
                                  style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600,
                                    color: a['submitted'] == true ? Colors.green : isOverdue ? Colors.red : Colors.blue,
                                  ),
                                ),
                              ),
                            ]),
                            const SizedBox(height: 4),
                            Text('${a['course_name'] ?? ''} (${a['course_code'] ?? ''})', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                            if (a['description'] != null && a['description'].isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(a['description'], style: TextStyle(color: Colors.grey[700])),
                            ],
                            const SizedBox(height: 8),
                            Row(children: [
                              Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                              const SizedBox(width: 4),
                              Text(
                                dueDate != null ? 'Due: ${DateFormat('dd MMM yyyy').format(dueDate)}' : 'No due date',
                                style: TextStyle(color: isOverdue ? Colors.red : Colors.grey[600], fontSize: 13),
                              ),
                              const Spacer(),
                              if (a['submitted'] == true && a['submitted_at'] != null)
                                Text('Submitted: ${DateFormat('dd MMM').format(DateTime.parse(a['submitted_at']))}',
                                  style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                            ]),
                            if (a['submitted'] != true) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => _submit(a['id']),
                                  icon: const Icon(Icons.upload_file, size: 18),
                                  label: const Text('Submit Assignment'),
                                  style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                                ),
                              ),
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
