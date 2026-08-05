import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class TeacherTimetable extends StatefulWidget {
  const TeacherTimetable({super.key});
  @override
  State<TeacherTimetable> createState() => _TeacherTimetableState();
}

class _TeacherTimetableState extends State<TeacherTimetable>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  final _auth = AuthService();
  late TabController _tabCtrl;
  int _teacherId = 0;
  Map<String, List> _slotsByDay = {};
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

    final userId = await _auth.getUserId();
    final tRes = await _api.getTeachers();
    for (final t in (tRes['data'] as List? ?? [])) {
      if ((t['user_id'] is int
              ? t['user_id']
              : int.tryParse('${t['user_id']}')) ==
          userId) {
        _teacherId = t['id'] is int ? t['id'] : int.tryParse('${t['id']}') ?? 0;
        break;
      }
    }

    final ttRes = await _api.getTimetable(teacherId: _teacherId);
    if (ttRes['success'] == true) {
      final allSlots = ttRes['data'] as List? ?? [];
      _slotsByDay = {};
      for (final d in days) {
        _slotsByDay[d] = allSlots.where((s) => s['day_of_week'] == d).toList();
      }
    }

    setState(() => _loading = false);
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
        title: const Text('My Timetable'),
        backgroundColor: AppConfig.teacherColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: const Color(0xFFFF6F00),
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
                      Text('No classes on $day',
                          style: TextStyle(color: Colors.grey[500])),
                    ]),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: daySlots.length,
                  itemBuilder: (_, i) {
                    final s = daySlots[i];
                    final start = _tm(s['start_time']);
                    final end = _tm(s['end_time']);
                    final now = DateFormat('HH:mm').format(DateTime.now());
                    final isOngoing = start <= now && end >= now;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: isOngoing
                            ? BorderSide(
                                color: AppConfig.teacherColor, width: 2)
                            : BorderSide.none,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 68,
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                              decoration: BoxDecoration(
                                color: isOngoing
                                    ? AppConfig.teacherColor
                                    : AppConfig.teacherColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(start,
                                        style: TextStyle(
                                          color: isOngoing
                                              ? Colors.white
                                              : AppConfig.teacherColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    Text(end,
                                        style: TextStyle(
                                          color: isOngoing
                                              ? Colors.white70
                                              : Colors.grey[500],
                                          fontSize: 11,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s['course_name'] ?? '',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16)),
                                  const SizedBox(height: 4),
                                  Text(
                                      '${s['course_code'] ?? ''} • ${s['room'] ?? ''}',
                                      style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 13)),
                                  if (isOngoing)
                                    Container(
                                      margin: const EdgeInsets.only(top: 6),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.green.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text('Ongoing',
                                          style: TextStyle(
                                              color: Colors.green,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500)),
                                    ),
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

extension on String {
  bool operator <=(String other) => compareTo(other) <= 0;

  bool operator >=(String other) => compareTo(other) >= 0;
}
