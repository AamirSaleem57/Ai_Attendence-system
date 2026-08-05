import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class ManageTimetable extends StatefulWidget {
  const ManageTimetable({super.key});
  @override
  State<ManageTimetable> createState() => _ManageTimetableState();
}

class _ManageTimetableState extends State<ManageTimetable>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late TabController _tabCtrl;
  List _slots = [];
  List _courses = [];
  List _teachers = [];
  bool _loading = true;

  static const days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday'
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: days.length, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final slotRes = await _api.getTimetable();
    final courseRes = await _api.getCourses();
    final teacherRes = await _api.getTeachers();
    if (slotRes['success'] == true) _slots = slotRes['data'] ?? [];
    if (courseRes['success'] == true) _courses = courseRes['data'] ?? [];
    if (teacherRes['success'] == true) _teachers = teacherRes['data'] ?? [];
    setState(() => _loading = false);
  }

  List _slotsForDay(String day) =>
      _slots.where((s) => s['day_of_week'] == day).toList();

  Future<void> _deleteSlot(int id) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Delete Slot'),
              content: const Text('Remove this timetable slot?'),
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
      await _api.deleteTimetableSlot(id);
      _load();
    }
  }

  void _showForm({Map? slot}) {
    int? selectedCourse =
        slot != null ? int.tryParse('${slot['course_id']}') : null;
    int? selectedTeacher =
        slot != null ? int.tryParse('${slot['teacher_id']}') : null;
    String selectedDay = slot?['day_of_week'] ?? 'Monday';
    final startCtrl =
        TextEditingController(text: slot?['start_time'] ?? '08:00');
    final endCtrl = TextEditingController(text: slot?['end_time'] ?? '09:00');
    final roomCtrl = TextEditingController(text: slot?['room'] ?? '');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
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
                      Text(slot == null ? 'Add Timetable Slot' : 'Edit Slot',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: selectedCourse,
                        decoration: const InputDecoration(
                            labelText: 'Course', border: OutlineInputBorder()),
                        items: _courses
                            .map((c) => DropdownMenuItem(
                                value: int.tryParse('${c['id']}'),
                                child: Text('${c['name']} (${c['code']})',
                                    overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) => selectedCourse = v,
                        validator: (v) => v == null ? 'Select course' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: selectedTeacher,
                        decoration: const InputDecoration(
                            labelText: 'Teacher', border: OutlineInputBorder()),
                        items: _teachers
                            .map((t) => DropdownMenuItem(
                                value: int.tryParse('${t['id']}'),
                                child: Text(t['name'] ?? '',
                                    overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) => selectedTeacher = v,
                        validator: (v) => v == null ? 'Select teacher' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: selectedDay,
                        decoration: const InputDecoration(
                            labelText: 'Day', border: OutlineInputBorder()),
                        items: days
                            .map((d) => DropdownMenuItem(
                                value: d,
                                child:
                                    Text(d, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) => selectedDay = v ?? 'Monday',
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: TextFormField(
                                controller: startCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Start Time (HH:MM)',
                                    border: OutlineInputBorder()))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: TextFormField(
                                controller: endCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'End Time (HH:MM)',
                                    border: OutlineInputBorder()))),
                      ]),
                      const SizedBox(height: 12),
                      TextFormField(
                          controller: roomCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Room', border: OutlineInputBorder())),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;
                            try {
                              final data = {
                                'course_id': selectedCourse,
                                'teacher_id': selectedTeacher,
                                'day_of_week': selectedDay,
                                'start_time': startCtrl.text,
                                'end_time': endCtrl.text,
                                'room': roomCtrl.text,
                              };
                              final res = slot == null
                                  ? await _api.addTimetableSlot(data)
                                  : await _api.editTimetableSlot(
                                      {'id': slot['id'], ...data});
                              if (ctx.mounted) Navigator.pop(ctx);
                              _load();
                              final msg = res['success'] == true
                                  ? (res['message'] ?? 'Done')
                                  : (res['detail'] ?? res['message'] ?? 'Failed');
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text(msg),
                                backgroundColor: res['success'] == true ? null : Colors.red,
                                behavior: SnackBarBehavior.floating,
                              ));
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Connection error: $e'), backgroundColor: Colors.red));
                            }
                          },
                          child:
                              Text(slot == null ? 'Add Slot' : 'Update Slot'),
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

  String _tm(dynamic t) {
    if (t == null) return '';
    final s = t.toString();
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  Color _colorForCourse(String code) {
    final hash = code.hashCode;
    return Colors.primaries[hash.abs() % Colors.primaries.length]
        .withOpacity(0.15);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Timetable'),
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: const Color(0xFFFFD700),
          tabs: days.map((d) => Tab(text: d.substring(0, 3))).toList(),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_timetable',
        backgroundColor: AppConfig.adminColor,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
        onPressed: () => _showForm(),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabCtrl,
              children: days.map((day) {
                final daySlots = _slotsForDay(day);
                if (daySlots.isEmpty) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.schedule, size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 12),
                      Text('No slots for $day',
                          style: TextStyle(color: Colors.grey[500])),
                    ]),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: daySlots.length,
                  itemBuilder: (_, i) {
                    final s = daySlots[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Container(
                          width: 54,
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 4),
                          decoration: BoxDecoration(
                            color: _colorForCourse(s['course_code'] ?? ''),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(_tm(s['start_time']),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ),
                        title: Text(
                            '${s['course_name'] ?? ''} (${s['course_code'] ?? ''})',
                            style:
                                const TextStyle(fontWeight: FontWeight.w500)),
                        subtitle: Text(
                            '${s['teacher_name'] ?? ''} • ${_tm(s['start_time'])} - ${_tm(s['end_time'])} • ${s['room'] ?? ''}'),
                        trailing: PopupMenuButton<String>(
                          onSelected: (val) {
                            if (val == 'edit') {
                              _showForm(slot: s);
                            } else if (val == 'delete') {
                              _deleteSlot(s['id']);
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit,
                                      color: Colors.blue, size: 20),
                                  SizedBox(width: 8),
                                  Text('Edit'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete,
                                      color: Colors.red, size: 20),
                                  SizedBox(width: 8),
                                  Text('Delete'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }).toList(),
            ),
    );
  }
}
