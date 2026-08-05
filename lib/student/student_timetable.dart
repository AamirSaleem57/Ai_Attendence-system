import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';

class StudentTimetable extends StatefulWidget {
  const StudentTimetable({super.key});
  @override
  State<StudentTimetable> createState() => _StudentTimetableState();
}

class _StudentTimetableState extends State<StudentTimetable>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late TabController _tabCtrl;
  List _allSlots = [];
  Map<String, List> _slotsByDay = {};
  bool _loading = true;

  static const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: days.length, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final todayIdx = days.indexOf(DateFormat('EEEE').format(DateTime.now()));
      if (todayIdx >= 0) _tabCtrl.animateTo(todayIdx);
    });
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    // Get student profile to learn section_id, then fetch filtered timetable
    final profileRes = await _api.getStudentProfile();
    int? sectionId;
    if (profileRes['success'] == true) {
      sectionId = profileRes['data']?['section_id'];
    }

    final ttRes = await _api.getTimetable(sectionId: sectionId);
    if (ttRes['success'] == true) {
      _allSlots = ttRes['data'] ?? [];
      _slotsByDay = {};
      for (final d in days) {
        _slotsByDay[d] = _allSlots.where((s) => s['day_of_week'] == d).toList();
      }
    }

    setState(() => _loading = false);
  }

  Color _colorForCourse(String code) {
    final hash = code.hashCode;
    return Colors.primaries[hash.abs() % Colors.primaries.length].withOpacity(0.15);
  }

  String _tm(dynamic t) {
    if (t == null) return '';
    final s = t.toString();
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Class Timetable'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: const Color(0xFFE91E63),
          tabs: days.map((d) => Tab(text: d.substring(0, 3))).toList(),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabCtrl,
              children: days.map((day) {
                final daySlots = _slotsByDay[day] ?? [];
                if (daySlots.isEmpty) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.event_busy, size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 8),
                      Text('No classes on $day', style: TextStyle(color: Colors.grey[500])),
                    ]),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: daySlots.length,
                  itemBuilder: (_, i) {
                    final s = daySlots[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 60,
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                              decoration: BoxDecoration(
                                color: _colorForCourse(s['course_code'] ?? ''),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Text(
                                  _tm(s['start_time']),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s['course_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${s['teacher_name'] ?? ''} • ${_tm(s['start_time'])} - ${_tm(s['end_time'])}',
                                    style: TextStyle(color: Colors.grey[600], fontSize: 13),
                                  ),
                                  const SizedBox(height: 2),
                                  Text('Room: ${s['room'] ?? 'N/A'}', style: TextStyle(color: AppConfig.studentColor, fontSize: 12, fontWeight: FontWeight.w500)),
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
