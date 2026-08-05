class AttendanceModel {
  final int id;
  final int studentId;
  final int courseId;
  final String date;
  final String? timeIn;
  final String status;
  final int? markedBy;
  final String method;
  final String? remarks;
  // Joined fields
  final String? studentName;
  final String? studentCode;
  final String? courseName;
  final String? courseCode;
  final String? markedByName;

  AttendanceModel({
    this.id = 0,
    this.studentId = 0,
    this.courseId = 0,
    this.date = '',
    this.timeIn,
    this.status = 'absent',
    this.markedBy,
    this.method = 'manual',
    this.remarks,
    this.studentName,
    this.studentCode,
    this.courseName,
    this.courseCode,
    this.markedByName,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    return AttendanceModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      studentId: json['student_id'] is int ? json['student_id'] : int.tryParse(json['student_id'].toString()) ?? 0,
      courseId: json['course_id'] is int ? json['course_id'] : int.tryParse(json['course_id'].toString()) ?? 0,
      date: json['date'] ?? '',
      timeIn: json['time_in'],
      status: json['status'] ?? 'absent',
      markedBy: json['marked_by'] is int ? json['marked_by'] : int.tryParse(json['marked_by'].toString()),
      method: json['method'] ?? 'manual',
      remarks: json['remarks'],
      studentName: json['student_name'],
      studentCode: json['student_code'],
      courseName: json['course_name'],
      courseCode: json['course_code'],
      markedByName: json['marked_by_name'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'student_id': studentId,
      'course_id': courseId,
      'date': date,
      'status': status,
      'method': method,
      'remarks': remarks,
    };
  }

  String get statusLabel {
    switch (status) {
      case 'present': return 'Present';
      case 'absent': return 'Absent';
      case 'late': return 'Late';
      case 'excused': return 'Excused';
      default: return status;
    }
  }

  bool get isPresent => status == 'present';
  bool get isAbsent => status == 'absent';
}
