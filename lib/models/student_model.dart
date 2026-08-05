class StudentModel {
  final int id;
  final int userId;
  final String studentCode;
  final String rollNumber;
  final String department;
  final String program;
  final String batch;
  final String year;
  final int semester;
  final String section;
  final String fatherName;
  final String gender;
  final String bloodGroup;
  final DateTime? dob;
  final String cnic;
  final String? faceEncoding;
  final String? facePhoto;
  final String? guardianName;
  final String? guardianPhone;
  final String? emergencyContact;
  final String? address;
  // Joined user fields
  final String name;
  final String email;
  final String? phone;
  final String? photo;
  final int courseCount;

  StudentModel({
    required this.id,
    required this.userId,
    required this.studentCode,
    this.rollNumber = '',
    this.name = '',
    this.email = '',
    this.department = '',
    this.program = '',
    this.batch = '',
    this.year = '1',
    this.semester = 1,
    this.section = '',
    this.fatherName = '',
    this.gender = '',
    this.bloodGroup = '',
    this.dob,
    this.cnic = '',
    this.faceEncoding,
    this.facePhoto,
    this.guardianName,
    this.guardianPhone,
    this.emergencyContact,
    this.address,
    this.phone,
    this.photo,
    this.courseCount = 0,
  });

  factory StudentModel.fromJson(Map<String, dynamic> json) {
    DateTime? parsedDob;
    if (json['dob'] != null && json['dob'].toString().isNotEmpty) {
      parsedDob = DateTime.tryParse(json['dob'].toString());
    }
    return StudentModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id'].toString()) ?? 0,
      studentCode: json['student_code'] ?? '',
      rollNumber: json['roll_number'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      department: json['department'] ?? '',
      program: json['program'] ?? '',
      batch: json['batch'] ?? '',
      year: json['year'] ?? '1',
      semester: json['semester'] is int ? json['semester'] : int.tryParse(json['semester'].toString()) ?? 1,
      section: json['section'] ?? '',
      fatherName: json['father_name'] ?? '',
      gender: json['gender'] ?? '',
      bloodGroup: json['blood_group'] ?? '',
      dob: parsedDob,
      cnic: json['cnic'] ?? '',
      faceEncoding: json['face_encoding'],
      facePhoto: json['face_photo'],
      guardianName: json['guardian_name'],
      guardianPhone: json['guardian_phone'],
      emergencyContact: json['emergency_contact'],
      address: json['address'],
      phone: json['phone'],
      photo: json['photo'],
      courseCount: json['course_count'] is int ? json['course_count'] : int.tryParse(json['course_count'].toString()) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_code': studentCode,
      'roll_number': rollNumber,
      'department': department,
      'program': program,
      'batch': batch,
      'year': year,
      'semester': semester,
      'section': section,
      'father_name': fatherName,
      'gender': gender,
      'blood_group': bloodGroup,
      'dob': dob?.toIso8601String().split('T')[0],
      'cnic': cnic,
      'guardian_name': guardianName,
      'guardian_phone': guardianPhone,
      'emergency_contact': emergencyContact,
      'address': address,
      'face_photo': facePhoto,
    };
  }
}
