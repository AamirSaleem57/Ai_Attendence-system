class CourseModel {
  final int id;
  final String name;
  final String code;
  final String? description;
  final int credits;
  final String? department;
  final bool isActive;
  final int studentCount;
  final int scheduleCount;
  final String createdAt;

  CourseModel({
    required this.id,
    required this.name,
    required this.code,
    this.description,
    this.credits = 3,
    this.department,
    this.isActive = true,
    this.studentCount = 0,
    this.scheduleCount = 0,
    this.createdAt = '',
  });

  factory CourseModel.fromJson(Map<String, dynamic> json) {
    return CourseModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      code: json['code'] ?? '',
      description: json['description'],
      credits: json['credits'] is int ? json['credits'] : int.tryParse(json['credits'].toString()) ?? 3,
      department: json['department'],
      isActive: json['is_active'] == 1 || json['is_active'] == true || json['is_active'] == '1',
      studentCount: json['student_count'] is int ? json['student_count'] : int.tryParse(json['student_count'].toString()) ?? 0,
      scheduleCount: json['schedule_count'] is int ? json['schedule_count'] : int.tryParse(json['schedule_count'].toString()) ?? 0,
      createdAt: json['created_at'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'description': description,
      'credits': credits,
      'department': department,
    };
  }
}
