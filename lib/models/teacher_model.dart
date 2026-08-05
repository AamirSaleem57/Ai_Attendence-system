class TeacherModel {
  final int id;
  final int userId;
  final String teacherCode;
  final String department;
  final String? qualification;
  final String? joiningDate;
  // Joined user fields
  final String name;
  final String email;
  final String? phone;
  final String? photo;
  final int courseCount;

  TeacherModel({
    required this.id,
    required this.userId,
    required this.teacherCode,
    required this.name,
    required this.email,
    this.department = '',
    this.qualification,
    this.joiningDate,
    this.phone,
    this.photo,
    this.courseCount = 0,
  });

  factory TeacherModel.fromJson(Map<String, dynamic> json) {
    return TeacherModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id'].toString()) ?? 0,
      teacherCode: json['teacher_code'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      department: json['department'] ?? '',
      qualification: json['qualification'],
      joiningDate: json['joining_date'],
      phone: json['phone'],
      photo: json['photo'],
      courseCount: json['course_count'] is int ? json['course_count'] : int.tryParse(json['course_count'].toString()) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'teacher_code': teacherCode,
      'department': department,
      'qualification': qualification,
      'joining_date': joiningDate,
    };
  }
}
