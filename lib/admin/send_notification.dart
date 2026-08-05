import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class SendNotification extends StatefulWidget {
  const SendNotification({super.key});
  @override
  State<SendNotification> createState() => _SendNotificationState();
}

class _SendNotificationState extends State<SendNotification> {
  final _api = ApiService();
  final _titleCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  String _targetType = 'university';
  int? _targetId;
  List _departments = [];
  List _programs = [];
  List _semesters = [];
  List _sections = [];
  List _students = [];
  List _teachers = [];
  bool _loadingTargets = false;
  bool _sending = false;

  final _targetOptions = [
    {'value': 'university', 'label': 'Entire University', 'icon': Icons.public},
    {'value': 'department', 'label': 'Department', 'icon': Icons.business},
    {'value': 'program', 'label': 'Program', 'icon': Icons.school},
    {'value': 'semester', 'label': 'Semester', 'icon': Icons.grade},
    {'value': 'section', 'label': 'Section', 'icon': Icons.group},
    {
      'value': 'specific_student',
      'label': 'Specific Student',
      'icon': Icons.person
    },
    {
      'value': 'specific_teacher',
      'label': 'Specific Teacher',
      'icon': Icons.person_outline
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLookups() async {
    setState(() => _loadingTargets = true);

    final deps = await _api.getDepartments();
    if (deps['success'] == true) _departments = deps['data'] ?? [];

    final studs = await _api.getStudents();
    if (studs['success'] == true) _students = studs['data'] ?? [];

    final tees = await _api.getTeachers();
    if (tees['success'] == true) _teachers = tees['data'] ?? [];

    setState(() => _loadingTargets = false);
  }

  Future<void> _loadPrograms(int deptId) async {
    final res = await _api.getPrograms(departmentId: deptId);
    if (res['success'] == true) {
      _programs = res['data'] as List;
    }
  }

  Future<void> _loadSemesters(int progId) async {
    final res = await _api.getSemesters(programId: progId);
    if (res['success'] == true) {
      _semesters = res['data'] as List;
    }
  }

  Future<void> _loadSections(int semId) async {
    final res = await _api.getSections(semesterId: semId);
    if (res['success'] == true) {
      _sections = res['data'] as List;
    }
  }

  String _effectiveTargetType() {
    if (_targetType == 'specific_student' ||
        _targetType == 'specific_teacher') {
      return 'specific_user';
    }
    return _targetType;
  }

  Future<void> _send() async {
    if (_titleCtrl.text.trim().isEmpty || _msgCtrl.text.trim().isEmpty) {
      _showSnack('Title and message are required');
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await _api.sendNotification({
        'title': _titleCtrl.text.trim(),
        'message': _msgCtrl.text.trim(),
        'priority': 'medium',
        'notification_type': 'announcement',
        'target_type': _effectiveTargetType(),
        'target_id': _targetId,
      });
      setState(() => _sending = false);
      if (mounted) {
        final msg = res['success'] == true
            ? (res['message'] ?? 'Notification sent')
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: msg.contains('Failed') || msg.contains('fail')
          ? Colors.red
          : Colors.green,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Widget _buildTargetPicker() {
    switch (_targetType) {
      case 'department':
        return DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _targetId,
          decoration: InputDecoration(
              labelText: 'Select Department',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          items: _departments.map<DropdownMenuItem<int>>((d) {
            final m = d as Map;
            return DropdownMenuItem(
                value: m['id'] as int?,
                child: Text('${m['name'] ?? ''}',
                    overflow: TextOverflow.ellipsis));
          }).toList(),
          onChanged: (v) {
            setState(() => _targetId = v);
            if (v != null) _loadPrograms(v);
          },
        );
      case 'program':
        return DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _targetId,
          decoration: InputDecoration(
              labelText: 'Select Program',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          items: _programs.map<DropdownMenuItem<int>>((p) {
            final m = p as Map;
            return DropdownMenuItem(
                value: m['id'] as int?,
                child: Text('${m['name'] ?? ''}',
                    overflow: TextOverflow.ellipsis));
          }).toList(),
          onChanged: (v) {
            setState(() => _targetId = v);
            if (v != null) _loadSemesters(v);
          },
        );
      case 'semester':
        return DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _targetId,
          decoration: InputDecoration(
              labelText: 'Select Semester',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          items: _semesters.map<DropdownMenuItem<int>>((s) {
            final m = s as Map;
            return DropdownMenuItem(
                value: m['id'] as int?,
                child: Text(
                    m['semester_name'] ?? 'Semester ${m['semester_number']}',
                    overflow: TextOverflow.ellipsis));
          }).toList(),
          onChanged: (v) {
            setState(() => _targetId = v);
            if (v != null) _loadSections(v);
          },
        );
      case 'section':
        return DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _targetId,
          decoration: InputDecoration(
              labelText: 'Select Section',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          items: _sections.map<DropdownMenuItem<int>>((s) {
            final m = s as Map;
            return DropdownMenuItem(
                value: m['id'] as int?,
                child: Text('${m['name'] ?? ''}',
                    overflow: TextOverflow.ellipsis));
          }).toList(),
          onChanged: (v) => setState(() => _targetId = v),
        );
      case 'specific_student':
        return DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _targetId,
          decoration: InputDecoration(
              labelText: 'Select Student',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          items: _students.map<DropdownMenuItem<int>>((s) {
            final m = s as Map;
            return DropdownMenuItem(
                value: m['user_id'] as int?,
                child: Text('${m['name'] ?? ''} (${m['student_code'] ?? ''})',
                    overflow: TextOverflow.ellipsis));
          }).toList(),
          onChanged: (v) => setState(() => _targetId = v),
        );
      case 'specific_teacher':
        return DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _targetId,
          decoration: InputDecoration(
              labelText: 'Select Teacher',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          items: _teachers.map<DropdownMenuItem<int>>((t) {
            final m = t as Map;
            return DropdownMenuItem(
                value: m['user_id'] as int?,
                child: Text('${m['name'] ?? ''}',
                    overflow: TextOverflow.ellipsis));
          }).toList(),
          onChanged: (v) => setState(() => _targetId = v),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Send Notification'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
      ),
      body: _loadingTargets
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Compose Notification',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                        'Send to university, department, semester, section, or specific user',
                        style: TextStyle(color: Colors.grey[600])),
                    const SizedBox(height: 24),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _targetType,
                      decoration: InputDecoration(
                        labelText: 'Send To',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.group),
                      ),
                      items: _targetOptions.map<DropdownMenuItem<String>>((o) {
                        final m = o as Map;
                        return DropdownMenuItem(
                          value: m['value'] as String,
                          child: Row(children: [
                            Icon(m['icon'] as IconData,
                                size: 20, color: AppConfig.adminColor),
                            const SizedBox(width: 8),
                            Text(m['label'] as String,
                                overflow: TextOverflow.ellipsis),
                          ]),
                        );
                      }).toList(),
                      onChanged: (v) => setState(() {
                        _targetType = v ?? 'university';
                        _targetId = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    _buildTargetPicker(),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'Title',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.title),
                      ),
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
                          child: Icon(Icons.message),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _sending ? null : _send,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppConfig.adminColor,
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
                            _sending ? 'Sending...' : 'Send Notification',
                            style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ]),
            ),
    );
  }
}
