class LeaveModel {
  final int id;
  final int studentId;
  final int? courseId;
  final String fromDate;
  final String toDate;
  final String reason;
  final String status;
  final String? remarks;
  final int? reviewedBy;
  final String createdAt;
  // Joined fields
  final String? studentName;
  final String? studentCode;
  final String? department;
  final String? courseName;

  LeaveModel({
    this.id = 0,
    this.studentId = 0,
    this.courseId,
    this.fromDate = '',
    this.toDate = '',
    this.reason = '',
    this.status = 'pending',
    this.remarks,
    this.reviewedBy,
    this.createdAt = '',
    this.studentName,
    this.studentCode,
    this.department,
    this.courseName,
  });

  factory LeaveModel.fromJson(Map<String, dynamic> json) {
    return LeaveModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      studentId: json['student_id'] is int ? json['student_id'] : int.tryParse(json['student_id'].toString()) ?? 0,
      courseId: json['course_id'] is int ? json['course_id'] : int.tryParse(json['course_id'].toString()),
      fromDate: json['from_date'] ?? '',
      toDate: json['to_date'] ?? '',
      reason: json['reason'] ?? '',
      status: json['status'] ?? 'pending',
      remarks: json['remarks'],
      reviewedBy: json['reviewed_by'] is int ? json['reviewed_by'] : int.tryParse(json['reviewed_by'].toString()),
      createdAt: json['created_at'] ?? '',
      studentName: json['student_name'],
      studentCode: json['student_code'],
      department: json['department'],
      courseName: json['course_name'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'student_id': studentId,
      'course_id': courseId,
      'from_date': fromDate,
      'to_date': toDate,
      'reason': reason,
    };
  }

  String get statusLabel {
    switch (status) {
      case 'pending': return 'Pending';
      case 'approved': return 'Approved';
      case 'rejected': return 'Rejected';
      default: return status;
    }
  }

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
}
