import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../models/teacher_model.dart';

class ManageTeachers extends StatefulWidget {
  const ManageTeachers({super.key});
  @override
  State<ManageTeachers> createState() => _ManageTeachersState();
}

class _ManageTeachersState extends State<ManageTeachers> {
  final _api = ApiService();
  final _searchCtrl = TextEditingController();
  List<TeacherModel> _teachers = [];
  List<TeacherModel> _filtered = [];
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
    final res = await _api.getTeachers();
    if (res['success'] == true && res['data'] != null) {
      _teachers =
          (res['data'] as List).map((j) => TeacherModel.fromJson(j)).toList();
    }
    _filter();
  }

  void _filter() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = _teachers
          .where((t) =>
              t.name.toLowerCase().contains(q) ||
              t.teacherCode.toLowerCase().contains(q) ||
              t.email.toLowerCase().contains(q))
          .toList();
      _loading = false;
    });
  }

  Future<void> _delete(TeacherModel t) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Delete Teacher'),
              content: Text('Delete ${t.name}?'),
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
      await _api.deleteTeacher(t.id);
      _load();
    }
  }

  void _showForm({TeacherModel? teacher}) {
    final nameCtrl = TextEditingController(text: teacher?.name ?? '');
    final emailCtrl = TextEditingController(text: teacher?.email ?? '');
    final codeCtrl = TextEditingController(text: teacher?.teacherCode ?? '');
    final deptCtrl = TextEditingController(text: teacher?.department ?? '');
    final qualCtrl = TextEditingController(text: teacher?.qualification ?? '');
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
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(teacher == null ? 'Add Teacher' : 'Edit Teacher',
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
                              labelText: 'Teacher / Employee ID',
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
                      TextFormField(
                          controller: qualCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Qualification',
                              border: OutlineInputBorder())),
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
                                      'teacher_code': codeCtrl.text,
                                      'department': deptCtrl.text,
                                      'qualification': qualCtrl.text,
                                    };
                                    final res = teacher == null
                                        ? await _api.addTeacher(data)
                                        : await _api.editTeacher(
                                            {'id': teacher.id, ...data});
                                    setSheetState(() => saving = false);
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    _load();
                                    final msg = res['success'] == true
                                        ? (res['message'] ?? 'Done')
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
                              : Text(teacher == null
                                  ? 'Add Teacher'
                                  : 'Update Teacher'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Teachers'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by name, ID, or email...',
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
              ? const Center(child: Text('No teachers found'))
              : ListView.builder(
                  itemCount: _filtered.length,
                  padding: const EdgeInsets.only(top: 8, bottom: 80),
                  itemBuilder: (_, i) => Card(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppConfig.teacherColor.withOpacity(0.12),
                        child: Text(
                            _filtered[i].name.isNotEmpty
                                ? _filtered[i].name[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                                color: AppConfig.teacherColor,
                                fontWeight: FontWeight.bold)),
                      ),
                      title: Text(_filtered[i].name,
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text(
                          '${_filtered[i].teacherCode} • ${_filtered[i].department}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (val) {
                          if (val == 'edit') {
                            _showForm(teacher: _filtered[i]);
                          } else if (val == 'delete') {
                            _delete(_filtered[i]);
                          }
                        },
                        itemBuilder: (context) => [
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
                  ),
                ),
    );
  }
}
