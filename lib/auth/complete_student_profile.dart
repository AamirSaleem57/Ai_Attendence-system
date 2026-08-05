import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../config/app_config.dart';
import '../services/auth_service.dart';
import '../student/face_enrollment.dart';

class CompleteStudentProfile extends StatefulWidget {
  final String token;
  const CompleteStudentProfile({super.key, required this.token});
  @override
  State<CompleteStudentProfile> createState() => _CompleteStudentProfileState();
}

class _CompleteStudentProfileState extends State<CompleteStudentProfile> {
  final _formKey = GlobalKey<FormState>();
  final _auth = AuthService();

  final _nameCtrl = TextEditingController();
  final _fatherNameCtrl = TextEditingController();
  final _studentCodeCtrl = TextEditingController();
  final _rollNumberCtrl = TextEditingController();
  final _batchCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _cnicCtrl = TextEditingController();
  final _guardianNameCtrl = TextEditingController();
  final _guardianPhoneCtrl = TextEditingController();
  final _emergencyCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  String _gender = 'male';
  String _bloodGroup = '';
  DateTime? _dob;
  String? _profileImageBase64;
  bool _loading = false;
  int? _studentId;
  String? _studentCode;

  final _bloodGroups = ['', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  // Academic lookup state
  bool _academicLoading = true;
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _programs = [];
  List<Map<String, dynamic>> _semesters = [];
  List<Map<String, dynamic>> _sections = [];
  List<Map<String, dynamic>> _years = [];

  int? _selectedDepartmentId;
  int? _selectedProgramId;
  int? _selectedSemesterId;
  int? _selectedSectionId;
  int? _selectedYearId;

  @override
  void initState() {
    super.initState();
    _fetchAcademicData();
  }

  Future<void> _fetchAcademicData() async {
    try {
      final base = _auth.baseUrl;
      final results = await Future.wait([
        http
            .get(Uri.parse('${base}academic/departments'))
            .timeout(const Duration(seconds: 10)),
        http
            .get(Uri.parse('${base}academic/years'))
            .timeout(const Duration(seconds: 10)),
      ]);
      final deptData = jsonDecode(results[0].body) as List;
      final yearData = jsonDecode(results[1].body) as List;
      if (!mounted) return;
      setState(() {
        _departments = deptData.cast<Map<String, dynamic>>();
        _years = yearData.cast<Map<String, dynamic>>();
        _academicLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _academicLoading = false);
    }
  }

  Future<void> _fetchPrograms(int deptId) async {
    try {
      final res = await http
          .get(Uri.parse(
              '${_auth.baseUrl}academic/programs?department_id=$deptId'))
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body) as List;
      if (!mounted) return;
      setState(() {
        _programs = data.cast<Map<String, dynamic>>();
        _selectedProgramId = null;
        _semesters = [];
        _selectedSemesterId = null;
        _sections = [];
        _selectedSectionId = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _programs = [];
          _selectedProgramId = null;
          _semesters = [];
          _selectedSemesterId = null;
          _sections = [];
          _selectedSectionId = null;
        });
      }
    }
  }

  Future<void> _fetchSemesters(int progId) async {
    try {
      final res = await http
          .get(Uri.parse(
              '${_auth.baseUrl}academic/semesters?program_id=$progId'))
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body) as List;
      if (!mounted) return;
      setState(() {
        _semesters = data.cast<Map<String, dynamic>>();
        _selectedSemesterId = null;
        _sections = [];
        _selectedSectionId = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _semesters = [];
          _selectedSemesterId = null;
          _sections = [];
          _selectedSectionId = null;
        });
      }
    }
  }

  Future<void> _fetchSections(int semId) async {
    try {
      final res = await http
          .get(
              Uri.parse('${_auth.baseUrl}academic/sections?semester_id=$semId'))
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body) as List;
      if (!mounted) return;
      setState(() {
        _sections = data.cast<Map<String, dynamic>>();
        _selectedSectionId = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _sections = [];
          _selectedSectionId = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _fatherNameCtrl.dispose();
    _studentCodeCtrl.dispose();
    _rollNumberCtrl.dispose();
    _batchCtrl.dispose();
    _phoneCtrl.dispose();
    _cnicCtrl.dispose();
    _guardianNameCtrl.dispose();
    _guardianPhoneCtrl.dispose();
    _emergencyCtrl.dispose();
    _addressCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
        source: ImageSource.camera, maxWidth: 640, maxHeight: 640);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() => _profileImageBase64 = base64Encode(bytes));
  }

  Future<void> _pickDob() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1980),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDepartmentId == null) {
      _showError('Please select a department');
      return;
    }
    if (_selectedYearId == null) {
      _showError('Please select an academic year');
      return;
    }

    setState(() => _loading = true);

    final body = {
      'token': widget.token,
      'password': _passwordCtrl.text,
      'name': _nameCtrl.text.trim(),
      'father_name': _fatherNameCtrl.text.trim(),
      'student_code': _studentCodeCtrl.text.trim(),
      'roll_number': _rollNumberCtrl.text.trim(),
      'department_id': _selectedDepartmentId,
      'program_id': _selectedProgramId,
      'academic_year_id': _selectedYearId,
      'semester_id': _selectedSemesterId,
      'section_id': _selectedSectionId,
      'batch': _batchCtrl.text.trim(),
      'gender': _gender,
      'blood_group': _bloodGroup.isNotEmpty ? _bloodGroup : null,
      'dob': _dob?.toIso8601String().split('T')[0],
      'cnic': _cnicCtrl.text.trim().isNotEmpty ? _cnicCtrl.text.trim() : null,
      'phone': _phoneCtrl.text.trim(),
      'guardian_name': _guardianNameCtrl.text.trim().isNotEmpty
          ? _guardianNameCtrl.text.trim()
          : null,
      'guardian_phone': _guardianPhoneCtrl.text.trim().isNotEmpty
          ? _guardianPhoneCtrl.text.trim()
          : null,
      'emergency_contact': _emergencyCtrl.text.trim().isNotEmpty
          ? _emergencyCtrl.text.trim()
          : null,
      'address':
          _addressCtrl.text.trim().isNotEmpty ? _addressCtrl.text.trim() : null,
    };

    try {
      final response = await http
          .post(
            Uri.parse('${_auth.baseUrl}auth/complete-student-registration'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      final result = jsonDecode(response.body) as Map<String, dynamic>;

      if (!mounted) return;
      setState(() => _loading = false);

      if (result['success'] == true) {
        _studentId = result['student_id'];
        _studentCode = result['student_code'];

        if (_profileImageBase64 != null) {
          await _uploadProfilePic();
        }

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => FaceEnrollment(
              studentId: _studentId!,
              studentCode: _studentCode ?? '',
            ),
          ),
        );
      } else {
        _showError(
            result['detail'] ?? result['message'] ?? 'Registration failed');
      }
    } catch (e) {
      setState(() => _loading = false);
      _showError('Connection error: $e');
    }
  }

  Future<void> _uploadProfilePic() async {
    if (_profileImageBase64 == null) return;
    try {
      await http.post(
        Uri.parse('${_auth.baseUrl}student/upload-profile-picture'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'image_base64': _profileImageBase64}),
      );
    } catch (e) {
      if (mounted) _showError('Profile picture upload failed: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Profile'),
        backgroundColor: AppConfig.studentColor,
        foregroundColor: Colors.white,
      ),
      body: _academicLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Create your profile',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('Fill in your details to complete registration.',
                        style: TextStyle(color: Colors.grey[600])),
                    const SizedBox(height: 20),
                    GestureDetector(
                      onTap: _pickImage,
                      child: Center(
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 44,
                              backgroundColor:
                                  AppConfig.studentColor.withOpacity(0.12),
                              backgroundImage: _profileImageBase64 != null
                                  ? MemoryImage(
                                      base64Decode(_profileImageBase64!))
                                  : null,
                              child: _profileImageBase64 == null
                                  ? Icon(Icons.camera_alt,
                                      size: 36, color: AppConfig.studentColor)
                                  : null,
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: AppConfig.studentColor,
                                child: const Icon(Icons.camera_alt,
                                    size: 14, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _section('Account'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Create Password *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.lock_outlined)),
                      validator: (v) => (v == null || v.length < 6)
                          ? 'Min 6 characters'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmPasswordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Confirm Password *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.lock_outlined)),
                      validator: (v) => v != _passwordCtrl.text
                          ? 'Passwords do not match'
                          : null,
                    ),
                    const SizedBox(height: 20),
                    _section('Personal Information'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Full Name *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.person)),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _fatherNameCtrl,
                      decoration: const InputDecoration(
                          labelText: "Father's Name *",
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.person_outline)),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _gender,
                          decoration: const InputDecoration(
                              labelText: 'Gender *',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.wc)),
                          items: const [
                            DropdownMenuItem(
                                value: 'male', child: Text('Male')),
                            DropdownMenuItem(
                                value: 'female', child: Text('Female')),
                            DropdownMenuItem(
                                value: 'other', child: Text('Other')),
                          ],
                          onChanged: (v) =>
                              setState(() => _gender = v ?? 'male'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _bloodGroup,
                          decoration: const InputDecoration(
                              labelText: 'Blood Group',
                              border: OutlineInputBorder()),
                          items: _bloodGroups
                              .map((bg) => DropdownMenuItem(
                                  value: bg,
                                  child: Text(bg.isEmpty ? '--' : bg)))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _bloodGroup = v ?? ''),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _pickDob,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                            labelText: 'Date of Birth',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.calendar_today)),
                        child: Text(_dob != null
                            ? '${_dob!.day}/${_dob!.month}/${_dob!.year}'
                            : 'Tap to select'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _cnicCtrl,
                      decoration: const InputDecoration(
                          labelText: 'CNIC (optional)',
                          border: OutlineInputBorder(),
                          hintText: 'XXXXX-XXXXXXX-X'),
                    ),
                    const SizedBox(height: 20),
                    _section('Academic Information'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      initialValue: _selectedDepartmentId,
                      decoration: const InputDecoration(
                          labelText: 'Department *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.school)),
                      items: _departments
                          .map((d) => DropdownMenuItem(
                              value: d['id'] as int,
                              child: Text(d['name'] ?? '')))
                          .toList(),
                      onChanged: (v) {
                        setState(() => _selectedDepartmentId = v);
                        if (v != null) _fetchPrograms(v);
                      },
                      validator: (v) => v == null ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _selectedProgramId,
                      decoration: const InputDecoration(
                          labelText: 'Program',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.menu_book)),
                      items: _programs
                          .map((p) => DropdownMenuItem(
                              value: p['id'] as int,
                              child: Text(p['name'] ?? '')))
                          .toList(),
                      onChanged: (v) {
                        setState(() => _selectedProgramId = v);
                        if (v != null) _fetchSemesters(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _selectedSemesterId,
                          decoration: const InputDecoration(
                              labelText: 'Semester',
                              border: OutlineInputBorder()),
                          items: _semesters
                              .map((s) => DropdownMenuItem(
                                  value: s['id'] as int,
                                  child: Text(s['name'] ?? '')))
                              .toList(),
                          onChanged: (v) {
                            setState(() => _selectedSemesterId = v);
                            if (v != null) _fetchSections(v);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _selectedSectionId,
                          decoration: const InputDecoration(
                              labelText: 'Section',
                              border: OutlineInputBorder()),
                          items: _sections
                              .map((s) => DropdownMenuItem(
                                  value: s['id'] as int,
                                  child: Text(s['name'] ?? '')))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _selectedSectionId = v),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _selectedYearId,
                      decoration: const InputDecoration(
                          labelText: 'Academic Year *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.calendar_today)),
                      items: _years
                          .map((y) => DropdownMenuItem(
                              value: y['id'] as int,
                              child: Text(y['name'] ?? '')))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedYearId = v),
                      validator: (v) => v == null ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _studentCodeCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Student/Registration No *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.badge)),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _rollNumberCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Roll Number *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.numbers)),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _batchCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Batch/Year *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.calendar_view_week)),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 20),
                    _section('Contact'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: 'Phone Number *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.phone)),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _guardianNameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Guardian Name (optional)',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.people)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _guardianPhoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: 'Guardian Phone (optional)',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.phone)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emergencyCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: 'Emergency Contact (optional)',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.emergency)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _addressCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                          labelText: 'Address (optional)',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.home)),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppConfig.studentColor,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: _loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.arrow_forward),
                        label: Text(_loading
                            ? 'Saving...'
                            : 'Save & Continue to Face Registration'),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _section(String title) {
    return Text(title,
        style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppConfig.studentColor));
  }
}
