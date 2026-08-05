import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class SendAssignment extends StatefulWidget {
  const SendAssignment({super.key});
  @override
  State<SendAssignment> createState() => _SendAssignmentState();
}

class _SendAssignmentState extends State<SendAssignment> {
  final _api = ApiService();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  int? _selectedAllocationId;
  DateTime? _dueDate;
  String? _fileBase64;
  String? _fileName;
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
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final res = await _api.getSubjectAllocations();
    if (res['success'] == true) {
      _allocations = res['data'] ?? [];
    }
    setState(() => _loading = false);
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles();
    if (result != null && result.files.single.path != null) {
      final file = File(result.files.single.path!);
      final bytes = await file.readAsBytes();
      setState(() {
        _fileBase64 = base64Encode(bytes);
        _fileName = result.files.single.name;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 7)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)));
    if (picked != null) setState(() => _dueDate = picked);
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
    if (_dueDate == null) {
      _showSnack('Please select a due date');
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await _api.uploadAssignment({
        'subject_allocation_id': _selectedAllocationId,
        'title': title,
        'description': _descCtrl.text.trim(),
        'due_date': _dueDate!.toIso8601String(),
        if (_fileBase64 != null) 'file_base64': _fileBase64,
        if (_fileName != null) 'file_name': _fileName,
      });
      setState(() => _sending = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Assignment published')
            : (res['detail'] ?? res['message'] ?? 'Failed');
        _showSnack(msg);
        if (res['success'] == true) {
          _titleCtrl.clear();
          _descCtrl.clear();
          setState(() {
            _dueDate = null;
            _fileBase64 = null;
            _fileName = null;
          });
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
          title: const Text('Post Assignment'),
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
                    TextFormField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                          labelText: 'Assignment Title',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.title)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'Description (optional)',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Padding(
                            padding: EdgeInsets.only(bottom: 60),
                            child: Icon(Icons.description)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickDate,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Due Date',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.calendar_today),
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                        ),
                        child: Text(_dueDate != null
                            ? '${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}'
                            : 'Tap to select'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _pickFile,
                      icon: const Icon(Icons.attach_file),
                      label: Text(_fileName != null
                          ? 'File: $_fileName'
                          : 'Attach File (optional)'),
                      style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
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
                            : const Icon(Icons.upload_file),
                        label: Text(
                            _sending ? 'Publishing...' : 'Publish Assignment',
                            style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ]),
            ),
    );
  }
}
