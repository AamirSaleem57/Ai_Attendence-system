from sqlalchemy import Column, Integer, String, Text, ForeignKey, Enum, Date, Time, DateTime, Float, TIMESTAMP, func, Boolean
from sqlalchemy.orm import relationship
from ..core.database import Base

# ===================================================
# 1. users
# ===================================================
class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    role = Column(Enum("super_admin", "admin", "teacher", "student"), nullable=False, index=True)
    name = Column(String(100), nullable=False)
    email = Column(String(100), nullable=False, unique=True, index=True)
    password_hash = Column(String(255), nullable=False)
    token = Column(String(500), default=None)  # Stores the latest refresh token
    phone = Column(String(20), default=None)
    photo = Column(String(255), default=None)
    is_active = Column(Integer, default=1)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    # Relationships
    admin_profile = relationship("Admin", back_populates="user", uselist=False, cascade="all, delete-orphan")
    teacher_profile = relationship("Teacher", back_populates="user", uselist=False, cascade="all, delete-orphan")
    student_profile = relationship("Student", back_populates="user", uselist=False, cascade="all, delete-orphan")
    sessions = relationship("ActiveSession", back_populates="user", cascade="all, delete")
    login_logs = relationship("LoginHistory", back_populates="user", cascade="all, delete")

# ===================================================
# 2. login_history
# ===================================================
class LoginHistory(Base):
    __tablename__ = "login_history"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    ip_address = Column(String(45), default=None)
    user_agent = Column(Text, default=None)
    status = Column(Enum("success", "failed"), nullable=False)
    failure_reason = Column(String(255), default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())

    user = relationship("User", back_populates="login_logs")

# ===================================================
# 3. active_sessions
# ===================================================
class ActiveSession(Base):
    __tablename__ = "active_sessions"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    token_hash = Column(String(255), nullable=False, unique=True, index=True)
    device_info = Column(String(255), default=None)
    ip_address = Column(String(45), default=None)
    expires_at = Column(TIMESTAMP, nullable=False)
    created_at = Column(TIMESTAMP, server_default=func.now())

    user = relationship("User", back_populates="sessions")

# ===================================================
# 4. otp_verifications
# ===================================================
class OtpVerification(Base):
    __tablename__ = "otp_verifications"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, default=None)
    email_or_phone = Column(String(100), nullable=False, index=True)
    otp_code = Column(String(6), nullable=False)
    purpose = Column(Enum("login", "register", "reset_password"), nullable=False)
    expires_at = Column(TIMESTAMP, nullable=False)
    is_verified = Column(Integer, default=0)
    created_at = Column(TIMESTAMP, server_default=func.now())

# ===================================================
# 5. invitations
# ===================================================
class Invitation(Base):
    __tablename__ = "invitations"

    id = Column(Integer, primary_key=True, index=True)
    email_or_phone = Column(String(100), nullable=False, unique=True)
    role = Column(Enum("admin", "teacher", "student"), nullable=False)
    token = Column(String(255), nullable=False, unique=True, index=True)
    otp_code = Column(String(6), default=None)
    status = Column(Enum("pending", "registered", "expired"), default="pending")
    expires_at = Column(TIMESTAMP, nullable=False)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

# ===================================================
# 6. admins
# ===================================================
class Admin(Base):
    __tablename__ = "admins"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True)
    employee_id = Column(String(50), nullable=False, unique=True)
    department = Column(String(100), default="Administration")

    user = relationship("User", back_populates="admin_profile")

# ===================================================
# 7. academic_years
# ===================================================
class AcademicYear(Base):
    __tablename__ = "academic_years"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(50), nullable=False, unique=True)
    start_date = Column(Date, nullable=False)
    end_date = Column(Date, nullable=False)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    semesters = relationship("Semester", back_populates="academic_year", cascade="all, delete")

# ===================================================
# 8. departments
# ===================================================
class Department(Base):
    __tablename__ = "departments"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(150), nullable=False, unique=True)
    code = Column(String(50), nullable=False, unique=True, index=True)
    head_of_department = Column(String(100), default=None)
    description = Column(Text, default=None)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    programs = relationship("Program", back_populates="department", cascade="all, delete")
    teachers = relationship("Teacher", back_populates="department", cascade="all, delete")
    students = relationship("Student", back_populates="department", cascade="all, delete")

# ===================================================
# 9. programs
# ===================================================
class Program(Base):
    __tablename__ = "programs"

    id = Column(Integer, primary_key=True, index=True)
    department_id = Column(Integer, ForeignKey("departments.id", ondelete="CASCADE"), nullable=False)
    name = Column(String(150), nullable=False)
    code = Column(String(50), nullable=False, unique=True, index=True)
    duration_semesters = Column(Integer, default=8)
    credit_hours = Column(Integer, default=130)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    department = relationship("Department", back_populates="programs")
    semesters = relationship("Semester", back_populates="program", cascade="all, delete")

# ===================================================
# 10. semesters
# ===================================================
class Semester(Base):
    __tablename__ = "semesters"

    id = Column(Integer, primary_key=True, index=True)
    program_id = Column(Integer, ForeignKey("programs.id", ondelete="CASCADE"), nullable=False)
    academic_year_id = Column(Integer, ForeignKey("academic_years.id", ondelete="CASCADE"), nullable=False)
    semester_number = Column(Integer, nullable=False)
    semester_name = Column(String(100), nullable=False)
    start_date = Column(Date, nullable=False)
    end_date = Column(Date, nullable=False)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    program = relationship("Program", back_populates="semesters")
    academic_year = relationship("AcademicYear", back_populates="semesters")
    sections = relationship("Section", back_populates="semester", cascade="all, delete")
    subjects = relationship("Subject", back_populates="semester", cascade="all, delete")

# ===================================================
# 11. sections
# ===================================================
class Section(Base):
    __tablename__ = "sections"

    id = Column(Integer, primary_key=True, index=True)
    semester_id = Column(Integer, ForeignKey("semesters.id", ondelete="CASCADE"), nullable=False)
    name = Column(String(50), nullable=False)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    semester = relationship("Semester", back_populates="sections")
    subject_allocations = relationship("SubjectAllocation", back_populates="section", cascade="all, delete")

# ===================================================
# 12. classrooms
# ===================================================
class Classroom(Base):
    __tablename__ = "classrooms"

    id = Column(Integer, primary_key=True, index=True)
    building = Column(String(100), nullable=False)
    block = Column(String(50), default=None)
    room_number = Column(String(50), nullable=False)
    capacity = Column(Integer, default=50)
    room_type = Column(Enum("theory", "lab", "seminar"), default="theory")
    availability = Column(Integer, default=1)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    timetable_slots = relationship("Timetable", back_populates="classroom", cascade="all, delete")

# ===================================================
# 13. subjects
# ===================================================
class Subject(Base):
    __tablename__ = "subjects"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(150), nullable=False)
    code = Column(String(50), nullable=False, unique=True, index=True)
    credit_hours = Column(Integer, default=3)
    theory_hours = Column(Integer, default=3)
    lab_hours = Column(Integer, default=0)
    department_id = Column(Integer, ForeignKey("departments.id", ondelete="CASCADE"), nullable=False)
    program_id = Column(Integer, ForeignKey("programs.id", ondelete="CASCADE"), nullable=False)
    semester_id = Column(Integer, ForeignKey("semesters.id", ondelete="CASCADE"), nullable=False)
    description = Column(Text, default=None)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    semester = relationship("Semester", back_populates="subjects")
    allocations = relationship("SubjectAllocation", back_populates="subject", cascade="all, delete")
    enrollments = relationship("StudentEnrollment", back_populates="subject", cascade="all, delete")
    corrections = relationship("AttendanceCorrection", back_populates="course", cascade="all, delete")
    attendance_details = relationship("AttendanceDetail", back_populates="course", cascade="all, delete")

# ===================================================
# 14. teachers
# ===================================================
class Teacher(Base):
    __tablename__ = "teachers"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True)
    teacher_code = Column(String(50), nullable=False, unique=True, index=True)
    department_id = Column(Integer, ForeignKey("departments.id", ondelete="CASCADE"), nullable=False)
    qualification = Column(String(255), default=None)
    joining_date = Column(Date, default=None)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    user = relationship("User", back_populates="teacher_profile")
    department = relationship("Department", back_populates="teachers")
    allocations = relationship("SubjectAllocation", back_populates="teacher", cascade="all, delete")

# ===================================================
# 15. subject_allocations
# ===================================================
class SubjectAllocation(Base):
    __tablename__ = "subject_allocations"

    id = Column(Integer, primary_key=True, index=True)
    subject_id = Column(Integer, ForeignKey("subjects.id", ondelete="CASCADE"), nullable=False)
    section_id = Column(Integer, ForeignKey("sections.id", ondelete="CASCADE"), nullable=False)
    teacher_id = Column(Integer, ForeignKey("teachers.id", ondelete="CASCADE"), nullable=False)
    academic_year_id = Column(Integer, ForeignKey("academic_years.id", ondelete="CASCADE"), nullable=False)
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    subject = relationship("Subject", back_populates="allocations")
    section = relationship("Section", back_populates="subject_allocations")
    teacher = relationship("Teacher", back_populates="allocations")
    timetable_slots = relationship("Timetable", back_populates="allocation", cascade="all, delete")
    assignments = relationship("Assignment", back_populates="allocation", cascade="all, delete")
    exams = relationship("ExamSchedule", back_populates="allocation", cascade="all, delete")
    rules = relationship("AttendanceRule", back_populates="allocation", uselist=False, cascade="all, delete")

# ===================================================
# 16. students
# ===================================================
class Student(Base):
    __tablename__ = "students"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True)
    student_code = Column(String(50), nullable=False, unique=True, index=True)
    roll_number = Column(String(50), nullable=False, unique=True, index=True)
    father_name = Column(String(100), default=None)
    department_id = Column(Integer, ForeignKey("departments.id", ondelete="CASCADE"), nullable=False)
    program_id = Column(Integer, ForeignKey("programs.id", ondelete="CASCADE"), nullable=False)
    academic_year_id = Column(Integer, ForeignKey("academic_years.id", ondelete="CASCADE"), nullable=False)
    semester_id = Column(Integer, ForeignKey("semesters.id", ondelete="CASCADE"), nullable=False)
    section_id = Column(Integer, ForeignKey("sections.id", ondelete="CASCADE"), nullable=False)
    batch = Column(String(20), nullable=False)
    gender = Column(String(20), default=None)
    blood_group = Column(String(10), default=None)
    dob = Column(Date, default=None)
    cnic = Column(String(20), default=None)
    guardian_name = Column(String(100), default=None)
    guardian_phone = Column(String(20), default=None)
    emergency_contact = Column(String(20), default=None)
    address = Column(Text, default=None)
    registration_status = Column(Enum("pending_profile", "pending_face", "pending_approval", "approved", "rejected"), default="pending_profile")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    user = relationship("User", back_populates="student_profile")
    department = relationship("Department", back_populates="students")
    program = relationship("Program")
    semester = relationship("Semester")
    section = relationship("Section")
    academic_year = relationship("AcademicYear")
    enrollments = relationship("StudentEnrollment", back_populates="student", cascade="all, delete")
    face_embeddings = relationship("StudentFaceEmbedding", back_populates="student", cascade="all, delete")
    attendance_records = relationship("AttendanceDetail", back_populates="student", cascade="all, delete")
    corrections = relationship("AttendanceCorrection", back_populates="student", cascade="all, delete")
    submissions = relationship("AssignmentSubmission", back_populates="student", cascade="all, delete")

# ===================================================
# 17. student_enrollments
# ===================================================
class StudentEnrollment(Base):
    __tablename__ = "student_enrollments"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("students.id", ondelete="CASCADE"), nullable=False)
    subject_id = Column(Integer, ForeignKey("subjects.id", ondelete="CASCADE"), nullable=False)
    status = Column(Enum("active", "withdrawn", "completed"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    student = relationship("Student", back_populates="enrollments")
    subject = relationship("Subject", back_populates="enrollments")

# ===================================================
# 18. student_face_embeddings
# ===================================================
class StudentFaceEmbedding(Base):
    __tablename__ = "student_face_embeddings"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("students.id", ondelete="CASCADE"), nullable=False)
    embedding = Column(Text, nullable=False)
    pose = Column(String(50), nullable=False)
    version = Column(Integer, default=1)
    is_approved = Column(Integer, default=0)
    created_at = Column(TIMESTAMP, server_default=func.now())

    student = relationship("Student", back_populates="face_embeddings")

# ===================================================
# 19. timetable
# ===================================================
class Timetable(Base):
    __tablename__ = "timetable"

    id = Column(Integer, primary_key=True, index=True)
    subject_allocation_id = Column(Integer, ForeignKey("subject_allocations.id", ondelete="CASCADE"), nullable=False)
    classroom_id = Column(Integer, ForeignKey("classrooms.id", ondelete="CASCADE"), nullable=False)
    day_of_week = Column(Enum("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"), nullable=False)
    start_time = Column(Time, nullable=False)
    end_time = Column(Time, nullable=False)
    lecture_type = Column(Enum("theory", "lab", "online", "hybrid"), default="theory")
    status = Column(Enum("active", "inactive"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    allocation = relationship("SubjectAllocation", back_populates="timetable_slots")
    classroom = relationship("Classroom", back_populates="timetable_slots")
    lectures = relationship("Lecture", back_populates="timetable", cascade="all, delete")

# ===================================================
# 20. lectures
# ===================================================
class Lecture(Base):
    __tablename__ = "lectures"

    id = Column(Integer, primary_key=True, index=True)
    timetable_id = Column(Integer, ForeignKey("timetable.id", ondelete="CASCADE"), nullable=False)
    lecture_number = Column(Integer, nullable=False)
    lecture_topic = Column(String(255), default=None)
    lecture_date = Column(Date, nullable=False, index=True)
    lecture_duration = Column(Integer, default=90)
    status = Column(Enum("scheduled", "ongoing", "completed", "cancelled"), default="scheduled")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    timetable = relationship("Timetable", back_populates="lectures")
    session = relationship("AttendanceSession", back_populates="lecture", uselist=False, cascade="all, delete-orphan")

# ===================================================
# 21. attendance_rules
# ===================================================
class AttendanceRule(Base):
    __tablename__ = "attendance_rules"

    id = Column(Integer, primary_key=True, index=True)
    subject_allocation_id = Column(Integer, ForeignKey("subject_allocations.id", ondelete="CASCADE"), nullable=False, unique=True)
    start_time_offset = Column(Integer, default=10)
    late_time_limit = Column(Integer, default=15)
    closing_time_offset = Column(Integer, default=10)
    grace_period = Column(Integer, default=5)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    allocation = relationship("SubjectAllocation", back_populates="rules")

# ===================================================
# 22. attendance_sessions
# ===================================================
class AttendanceSession(Base):
    __tablename__ = "attendance_sessions"

    id = Column(Integer, primary_key=True, index=True)
    lecture_id = Column(Integer, ForeignKey("lectures.id", ondelete="CASCADE"), nullable=False, unique=True)
    start_time = Column(DateTime, nullable=False)
    end_time = Column(DateTime, nullable=False)
    status = Column(Enum("open", "closed"), default="closed")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    lecture = relationship("Lecture", back_populates="session")
    details = relationship("AttendanceDetail", back_populates="session", cascade="all, delete")

# ===================================================
# 23. attendance_details
# ===================================================
class AttendanceDetail(Base):
    __tablename__ = "attendance_details"

    id = Column(Integer, primary_key=True, index=True)
    attendance_session_id = Column(Integer, ForeignKey("attendance_sessions.id", ondelete="CASCADE"), nullable=False)
    student_id = Column(Integer, ForeignKey("students.id", ondelete="CASCADE"), nullable=False)
    course_id = Column(Integer, ForeignKey("subjects.id", ondelete="CASCADE"), index=True)
    date = Column(Date, index=True)
    time_in = Column(Time, default=None)
    status = Column(Enum("present", "absent", "late", "excused", "leave_approved", "medical_leave", "holiday"), nullable=False, default="absent")
    marked_by = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), default=None)
    method = Column(Enum("face", "manual", "offline"), default="manual")
    remarks = Column(Text, default=None)
    confidence = Column(Float, default=None)
    captured_image = Column(String(255), default=None)
    device_info = Column(String(255), default=None)
    ip_address = Column(String(45), default=None)
    gps_location = Column(String(100), default=None)
    ai_version = Column(String(50), default="1.0.0")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    session = relationship("AttendanceSession", back_populates="details")
    student = relationship("Student", back_populates="attendance_records")
    course = relationship("Subject", back_populates="attendance_details")
    corrections = relationship("AttendanceCorrection", back_populates="detail", cascade="all, delete")

# ===================================================
# 24. attendance_corrections
# ===================================================
class AttendanceCorrection(Base):
    __tablename__ = "attendance_corrections"

    id = Column(Integer, primary_key=True, index=True)
    attendance_detail_id = Column(Integer, ForeignKey("attendance_details.id", ondelete="CASCADE"), nullable=False)
    student_id = Column(Integer, ForeignKey("students.id", ondelete="CASCADE"), nullable=False)
    course_id = Column(Integer, ForeignKey("subjects.id", ondelete="CASCADE"), nullable=False, index=True)
    date = Column(Date, nullable=False)
    attendance_id = Column(Integer, default=None)  # direct FK to attendance_details.id (alias for convenience)
    requested_status = Column(Enum("present", "late", "excused"), nullable=False)
    reason = Column(Text, nullable=False)
    attachment_path = Column(String(255), default=None)
    status = Column(Enum("pending", "approved", "rejected", "forwarded_to_admin"), default="pending")
    reviewed_by = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), default=None)
    remarks = Column(Text, default=None)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    detail = relationship("AttendanceDetail", back_populates="corrections")
    student = relationship("Student", back_populates="corrections")
    course = relationship("Subject", back_populates="corrections")

# ===================================================
# 25. leave_requests
# ===================================================
class LeaveRequest(Base):
    __tablename__ = "leave_requests"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    leave_type = Column(Enum("casual", "medical", "emergency", 'duty', 'personal'), nullable=False)
    start_date = Column(Date, nullable=False)
    end_date = Column(Date, nullable=False)
    reason = Column(Text, nullable=False)
    attachment_path = Column(String(255), default=None)
    status = Column(Enum("pending", "approved", "rejected"), default="pending")
    approved_by = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), default=None)
    remarks = Column(Text, default=None)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

# ===================================================
# 26. assignments
# ===================================================
class Assignment(Base):
    __tablename__ = "assignments"

    id = Column(Integer, primary_key=True, index=True)
    subject_allocation_id = Column(Integer, ForeignKey("subject_allocations.id", ondelete="CASCADE"), nullable=False)
    title = Column(String(255), nullable=False)
    description = Column(Text, default=None)
    file_path = Column(String(255), default=None)
    due_date = Column(DateTime, nullable=False)
    status = Column(Enum("active", "closed"), default="active")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    allocation = relationship("SubjectAllocation", back_populates="assignments")
    submissions = relationship("AssignmentSubmission", back_populates="assignment", cascade="all, delete")

# ===================================================
# 27. assignment_submissions
# ===================================================
class AssignmentSubmission(Base):
    __tablename__ = "assignment_submissions"

    id = Column(Integer, primary_key=True, index=True)
    assignment_id = Column(Integer, ForeignKey("assignments.id", ondelete="CASCADE"), nullable=False)
    student_id = Column(Integer, ForeignKey("students.id", ondelete="CASCADE"), nullable=False)
    file_path = Column(String(255), nullable=False)
    submitted_at = Column(TIMESTAMP, server_default=func.now())
    remarks = Column(Text, default=None)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    assignment = relationship("Assignment", back_populates="submissions")
    student = relationship("Student", back_populates="submissions")

# ===================================================
# 28. exam_schedules
# ===================================================
class ExamSchedule(Base):
    __tablename__ = "exam_schedules"

    id = Column(Integer, primary_key=True, index=True)
    subject_allocation_id = Column(Integer, ForeignKey("subject_allocations.id", ondelete="CASCADE"), nullable=False)
    exam_type = Column(Enum("mid", "final", "quiz", "practical"), nullable=False)
    exam_date = Column(Date, nullable=False)
    start_time = Column(Time, nullable=False)
    end_time = Column(Time, nullable=False)
    classroom_id = Column(Integer, ForeignKey("classrooms.id", ondelete="CASCADE"), nullable=False)
    status = Column(Enum("scheduled", "completed", "postponed"), default="scheduled")
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    allocation = relationship("SubjectAllocation", back_populates="exams")
    classroom = relationship("Classroom")

# ===================================================
# 29. holidays
# ===================================================
class Holiday(Base):
    __tablename__ = "holidays"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(255), nullable=False)
    holiday_type = Column(Enum("public", "university", "department", "emergency"), default="public")
    start_date = Column(Date, nullable=False)
    end_date = Column(Date, nullable=False)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

# ===================================================
# 30. notifications
# ===================================================
class Notification(Base):
    __tablename__ = "notifications"

    id = Column(Integer, primary_key=True, index=True)
    sender_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    title = Column(String(200), nullable=False)
    message = Column(Text, nullable=False)
    priority = Column(Enum("low", "medium", "high"), default="medium")
    notification_type = Column(Enum("attendance_alert", "low_attendance", "assignment", "quiz", "exam", "holiday", "timetable_change", "leave_approval", "correction_decision", "profile_approval", "face_registration", "announcement"), nullable=False)
    target_type = Column(Enum("university", "department", "program", "semester", "section", "specific_user"), nullable=False)
    target_id = Column(Integer, default=None)
    is_deleted = Column(Integer, default=0, index=True)
    created_by = Column(Integer, default=None)
    updated_by = Column(Integer, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

    receivers = relationship("NotificationReceiver", back_populates="notification", cascade="all, delete")

# ===================================================
# 31. notification_receivers
# ===================================================
class NotificationReceiver(Base):
    __tablename__ = "notification_receivers"

    id = Column(Integer, primary_key=True, index=True)
    notification_id = Column(Integer, ForeignKey("notifications.id", ondelete="CASCADE"), nullable=False)
    receiver_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    is_read = Column(Integer, default=0)
    read_at = Column(TIMESTAMP, default=None)

    notification = relationship("Notification", back_populates="receivers")

# ===================================================
# 32. audit_logs
# ===================================================
class AuditLog(Base):
    __tablename__ = "audit_logs"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="SET NULL"), default=None)
    action = Column(String(100), nullable=False)
    details = Column(Text, default=None)
    ip_address = Column(String(45), default=None)
    user_agent = Column(Text, default=None)
    created_at = Column(TIMESTAMP, server_default=func.now())

    user = relationship("User")

# ===================================================
# 33. system_settings
# ===================================================
class SystemSetting(Base):
    __tablename__ = "system_settings"

    id = Column(Integer, primary_key=True, index=True)
    university_name = Column(String(255), default="Smart UMS University")
    liveness_threshold = Column(Float, default=0.5)
    quality_threshold = Column(Float, default=0.6)
    blur_threshold = Column(Float, default=100.0)
    lighting_min = Column(Integer, default=45)
    lighting_max = Column(Integer, default=225)
    recognition_threshold = Column(Float, default=0.50)
    backup_frequency = Column(Enum("daily", "weekly", "monthly"), default="daily")
    allow_unscheduled_lectures = Column(Integer, default=1)
    created_at = Column(TIMESTAMP, server_default=func.now())
    updated_at = Column(TIMESTAMP, server_default=func.now(), onupdate=func.now())

# Model aliases for backward compatibility with older API endpoints
Course = Subject
Enrollment = StudentEnrollment
Attendance = AttendanceDetail
Announcement = Notification
UniversityDepartment = Department
UniversityProgram = Program
