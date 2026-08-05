import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/face_api_service.dart';
import '../models/student_model.dart';
import 'face_versions.dart';

class ManageStudents extends StatefulWidget {
  const ManageStudents({super.key});
  @override
  State<ManageStudents> createState() => _ManageStudentsState();
}

class _ManageStudentsState extends State<ManageStudents> {
  final _api = ApiService();
  final _faceApi = FaceApiService();
  final _searchCtrl = TextEditingController();
  List<StudentModel> _students = [];
  List<StudentModel> _filtered = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(_filter);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await _api.getStudents();
    if (res['success'] == true && res['data'] != null) {
      _students =
          (res['data'] as List).map((j) => StudentModel.fromJson(j)).toList();
    }
    _filter();
  }

  void _filter() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = _students
          .where((s) =>
              s.name.toLowerCase().contains(q) ||
              s.studentCode.toLowerCase().contains(q) ||
              s.email.toLowerCase().contains(q))
          .toList();
      _loading = false;
    });
  }

  Future<void> _delete(StudentModel s) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Delete Student'),
              content: Text('Delete ${s.name}?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    child: const Text('Delete')),
              ],
            ));
    if (confirm == true) {
      await _api.deleteStudent(s.id);
      await _faceApi.deleteFace(s.studentCode);
      _load();
    }
  }

  void _showForm({StudentModel? student}) {
    final nameCtrl = TextEditingController(text: student?.name ?? '');
    final emailCtrl = TextEditingController(text: student?.email ?? '');
    final codeCtrl = TextEditingController(text: student?.studentCode ?? '');
    final deptCtrl = TextEditingController(text: student?.department ?? '');
    final yearCtrl = TextEditingController(text: student?.year ?? '1');
    final semesterCtrl =
        TextEditingController(text: student?.semester.toString() ?? '1');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool saving = false;
        return StatefulBuilder(builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(student == null ? 'Add Student' : 'Edit Student',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Full Name',
                              border: OutlineInputBorder()),
                          validator: (v) =>
                              v?.isEmpty == true ? 'Required' : null),
                      const SizedBox(height: 12),
                      TextFormField(
                          controller: emailCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Email', border: OutlineInputBorder()),
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => v?.contains('@') == true
                              ? null
                              : 'Valid email required'),
                      const SizedBox(height: 12),
                      TextFormField(
                          controller: codeCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Student Code (Roll No)',
                              border: OutlineInputBorder()),
                          validator: (v) =>
                              v?.isEmpty == true ? 'Required' : null),
                      const SizedBox(height: 12),
                      TextFormField(
                          controller: deptCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Department',
                              border: OutlineInputBorder())),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: TextFormField(
                                controller: yearCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Year',
                                    border: OutlineInputBorder()),
                                keyboardType: TextInputType.number)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: TextFormField(
                                controller: semesterCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Semester',
                                    border: OutlineInputBorder()),
                                keyboardType: TextInputType.number)),
                      ]),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setSheetState(() => saving = true);
                                  try {
                                    final data = {
                                      'name': nameCtrl.text,
                                      'email': emailCtrl.text,
                                      'student_code': codeCtrl.text,
                                      'department': deptCtrl.text,
                                      'year': yearCtrl.text,
                                      'semester':
                                          int.tryParse(semesterCtrl.text) ?? 1,
                                    };
                                    final res = student == null
                                        ? await _api.addStudent(data)
                                        : await _api.editStudent(
                                            {'id': student.id, ...data});
                                    setSheetState(() => saving = false);
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    _load();
                                    final msg = res['success'] == true
                                        ? (res['message'] ??
                                            (student == null ? 'Added' : 'Updated'))
                                        : (res['detail'] ?? res['message'] ?? 'Failed');
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(SnackBar(
                                      content: Text(msg),
                                      backgroundColor: res['success'] == true ? null : Colors.red,
                                      behavior: SnackBarBehavior.floating,
                                    ));
                                  } catch (e) {
                                    setSheetState(() => saving = false);
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(SnackBar(content: Text('Connection error: $e'), backgroundColor: Colors.red));
                                  }
                                },
                          child: saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : Text(student == null
                                  ? 'Add Student'
                                  : 'Update Student'),
                        ),
                      ),
                    ]),
              ),
            ),
          );
        });
      },
    );
  }

  Future<void> _registerFace(StudentModel s) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
          source: ImageSource.camera, maxWidth: 640, maxHeight: 640);
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final b64 = base64Encode(bytes);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Registering face...'),
          behavior: SnackBarBehavior.floating));
      final res = await _faceApi.registerFace(s.studentCode, b64);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(res['message'] ??
              (res['success'] == true ? 'Face registered' : 'Failed')),
          backgroundColor: res['success'] == true ? Colors.green : Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Camera error: $e'),
            behavior: SnackBarBehavior.floating));
      }
    }
  }

  Widget _buildStudentTile(StudentModel s) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppConfig.adminColor.withOpacity(0.12),
          child: Text(s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
              style: TextStyle(
                  color: AppConfig.adminColor, fontWeight: FontWeight.bold)),
        ),
        title:
            Text(s.name, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text('${s.studentCode} • ${s.department} • Yr ${s.year}'),
        trailing: PopupMenuButton<String>(
          onSelected: (val) {
            if (val == 'face') {
              _registerFace(s);
            } else if (val == 'versions') {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          FaceVersions(studentId: s.id, studentName: s.name)));
            } else if (val == 'edit') {
              _showForm(student: s);
            } else if (val == 'delete') {
              _delete(s);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'face',
              child: Row(
                children: [
                  Icon(Icons.face,
                      color: s.facePhoto != null ? Colors.green : Colors.grey,
                      size: 20),
                  const SizedBox(width: 8),
                  const Text('Register Face'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'versions',
              child: Row(
                children: [
                  Icon(Icons.history, color: Colors.brown, size: 20),
                  SizedBox(width: 8),
                  Text('Face Versions'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit, color: Colors.blue, size: 20),
                  SizedBox(width: 8),
                  Text('Edit'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, color: Colors.red, size: 20),
                  SizedBox(width: 8),
                  Text('Delete'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Students'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by name, roll no, or email...',
                prefixIcon: const Icon(Icons.search, color: Colors.white70),
                filled: true,
                fillColor: Colors.white.withOpacity(0.15),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _filtered.isEmpty
              ? const Center(child: Text('No students found'))
              : ListView.builder(
                  itemCount: _filtered.length,
                  padding: const EdgeInsets.only(top: 8, bottom: 80),
                  itemBuilder: (_, i) => _buildStudentTile(_filtered[i]),
                ),
    );
  }
}
