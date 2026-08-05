import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../models/course_model.dart';

class ManageCourses extends StatefulWidget {
  const ManageCourses({super.key});
  @override
  State<ManageCourses> createState() => _ManageCoursesState();
}

class _ManageCoursesState extends State<ManageCourses> {
  final _api = ApiService();
  List<CourseModel> _courses = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final cRes = await _api.getCourses();
    if (cRes['success'] == true && cRes['data'] != null) {
      _courses =
          (cRes['data'] as List).map((j) => CourseModel.fromJson(j)).toList();
    }
    setState(() => _loading = false);
  }

  Future<void> _delete(CourseModel c) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Delete Course'),
              content: Text('Delete ${c.name}?'),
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
      await _api.deleteCourse(c.id);
      _load();
    }
  }

  void _showForm({CourseModel? course}) {
    final nameCtrl = TextEditingController(text: course?.name ?? '');
    final codeCtrl = TextEditingController(text: course?.code ?? '');
    final deptCtrl = TextEditingController(text: course?.department ?? '');
    final creditsCtrl =
        TextEditingController(text: course?.credits.toString() ?? '3');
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
                      Text(course == null ? 'Add Course' : 'Edit Course',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Course Name',
                              border: OutlineInputBorder()),
                          validator: (v) =>
                              v?.isEmpty == true ? 'Required' : null),
                      const SizedBox(height: 12),
                      TextFormField(
                          controller: codeCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Course Code',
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
                          controller: creditsCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Credits',
                              border: OutlineInputBorder()),
                          keyboardType: TextInputType.number),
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
                                      'code': codeCtrl.text,
                                      'department': deptCtrl.text,
                                      'credits':
                                          int.tryParse(creditsCtrl.text) ?? 3,
                                    };
                                    final res = course == null
                                        ? await _api.addCourse(data)
                                        : await _api.editCourse(course.id, data);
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
                              : Text(course == null
                                  ? 'Add Course'
                                  : 'Update Course'),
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
        title: const Text('Manage Courses'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_courses',
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
        onPressed: () => _showForm(),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _courses.isEmpty
              ? const Center(child: Text('No courses'))
              : ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 80),
                  itemCount: _courses.length,
                  itemBuilder: (_, i) {
                    final c = _courses[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              const Color(0xFFE67E22).withOpacity(0.12),
                          child: Text(
                              c.code.isNotEmpty ? c.code[0].toUpperCase() : '?',
                              style: const TextStyle(
                                  color: Color(0xFFE67E22),
                                  fontWeight: FontWeight.bold)),
                        ),
                        title: Text(c.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w500)),
                        subtitle: Text(
                            '${c.code} • ${c.department ?? ''} • ${c.studentCount} students'),
                        trailing:
                            Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => _showForm(course: c)),
                          IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _delete(c)),
                        ]),
                      ),
                    );
                  },
                ),
    );
  }
}
