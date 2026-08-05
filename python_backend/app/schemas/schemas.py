from pydantic import BaseModel, EmailStr
from typing import Optional, List, Dict
from datetime import date, time, datetime

# Token Schemas
class Token(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str
    user: dict

class TokenPayload(BaseModel):
    sub: Optional[str] = None
    role: Optional[str] = None
    type: Optional[str] = None

class RefreshTokenRequest(BaseModel):
    refresh_token: str

# Login
class LoginRequest(BaseModel):
    email: EmailStr
    password: str
    role: str

# Registration invitations
class InvitationCreate(BaseModel):
    email_or_phone: str
    role: str

class InvitationVerify(BaseModel):
    token: str
    otp_code: Optional[str] = None

# Profile Completion
class StudentProfileComplete(BaseModel):
    token: str
    password: str
    name: str
    father_name: str
    student_code: str
    roll_number: str
    department_id: int
    program_id: int
    academic_year_id: int
    semester_id: int
    section_id: int
    batch: str
    gender: str
    blood_group: Optional[str] = None
    dob: Optional[date] = None
    cnic: Optional[str] = None
    phone: str
    guardian_name: Optional[str] = None
    guardian_phone: Optional[str] = None
    emergency_contact: Optional[str] = None
    address: Optional[str] = None

class TeacherProfileComplete(BaseModel):
    token: str
    password: str
    name: str
    teacher_code: str
    department_id: int
    qualification: Optional[str] = None
    joining_date: Optional[date] = None
    phone: str

# Academic Year
class AcademicYearCreate(BaseModel):
    name: str
    start_date: date
    end_date: date
    status: Optional[str] = "active"

# Department
class DepartmentCreate(BaseModel):
    name: str
    code: str
    head_of_department: Optional[str] = None
    description: Optional[str] = None
    status: Optional[str] = "active"

# Program
class ProgramCreate(BaseModel):
    department_id: int
    name: str
    code: str
    duration_semesters: Optional[int] = 8
    credit_hours: Optional[int] = 130
    status: Optional[str] = "active"

# Semester
class SemesterCreate(BaseModel):
    program_id: int
    academic_year_id: int
    semester_number: int
    semester_name: str
    start_date: date
    end_date: date
    status: Optional[str] = "active"

# Section
class SectionCreate(BaseModel):
    semester_id: int
    name: str
    status: Optional[str] = "active"

# Classroom
class ClassroomCreate(BaseModel):
    building: str
    block: Optional[str] = None
    room_number: str
    capacity: Optional[int] = 50
    room_type: Optional[str] = "theory"
    availability: Optional[int] = 1
    status: Optional[str] = "active"

# Subject
class SubjectCreate(BaseModel):
    name: str
    code: str
    credit_hours: int = 3
    theory_hours: int = 3
    lab_hours: int = 0
    department_id: int
    program_id: int
    semester_id: int
    description: Optional[str] = None
    status: Optional[str] = "active"

# Subject Allocation
class SubjectAllocationCreate(BaseModel):
    subject_id: int
    section_id: int
    teacher_id: int
    academic_year_id: int
    status: Optional[str] = "active"

# Timetable
class TimetableCreate(BaseModel):
    subject_allocation_id: int
    classroom_id: int
    day_of_week: str
    start_time: str # 'HH:MM' or 'HH:MM:SS'
    end_time: str   # 'HH:MM' or 'HH:MM:SS'
    lecture_type: Optional[str] = "theory"
    status: Optional[str] = "active"

# Lecture
class LectureCreate(BaseModel):
    timetable_id: int
    lecture_number: int
    lecture_topic: Optional[str] = None
    lecture_date: date
    lecture_duration: Optional[int] = 90
    status: Optional[str] = "scheduled"

# Attendance Rule
class AttendanceRuleCreate(BaseModel):
    subject_allocation_id: int
    start_time_offset: Optional[int] = 10
    late_time_limit: Optional[int] = 15
    closing_time_offset: Optional[int] = 10
    grace_period: Optional[int] = 5

# Attendance Session
class AttendanceSessionCreate(BaseModel):
    lecture_id: int
    start_time: datetime
    end_time: datetime
    status: Optional[str] = "closed"

# Attendance Detail (single record marking)
class AttendanceDetailCreate(BaseModel):
    attendance_session_id: int
    student_id: int
    time_in: Optional[time] = None
    status: str = "absent"
    method: Optional[str] = "manual"
    remarks: Optional[str] = None
    confidence: Optional[float] = None
    captured_image: Optional[str] = None
    device_info: Optional[str] = None
    ip_address: Optional[str] = None
    gps_location: Optional[str] = None

# Leave Request
class LeaveRequestCreate(BaseModel):
    leave_type: Optional[str] = "personal" # 'casual', 'medical', 'emergency', 'duty', 'personal'
    start_date: date
    end_date: date
    reason: str
    attachment_base64: Optional[str] = None
    attachment_name: Optional[str] = None

class LeaveRequestReview(BaseModel):
    status: str # 'approved', 'rejected'
    remarks: Optional[str] = None

# Correction Request
class CorrectionCreate(BaseModel):
    attendance_detail_id: int
    requested_status: str # 'present', 'late', 'excused'
    reason: str
    attachment_base64: Optional[str] = None
    attachment_name: Optional[str] = None

class CorrectionReview(BaseModel):
    status: str # 'approved', 'rejected', 'forwarded_to_admin'
    remarks: Optional[str] = None

# Assignments
class AssignmentCreate(BaseModel):
    subject_allocation_id: int
    title: str
    description: Optional[str] = None
    due_date: datetime
    file_base64: Optional[str] = None
    file_name: Optional[str] = None

class AssignmentSubmissionCreate(BaseModel):
    assignment_id: int
    file_base64: str
    file_name: str
    remarks: Optional[str] = None

# Exam Schedule
class ExamScheduleCreate(BaseModel):
    subject_allocation_id: int
    exam_type: str # 'mid', 'final', 'quiz', 'practical'
    exam_date: date
    start_time: str
    end_time: str
    classroom_id: int
    status: Optional[str] = "scheduled"

# Holiday
class HolidayCreate(BaseModel):
    name: str
    holiday_type: Optional[str] = "public" # 'public', 'university', 'department', 'emergency'
    start_date: date
    end_date: date

# Notification
class NotificationCreate(BaseModel):
    title: str
    message: str
    priority: Optional[str] = "medium"
    notification_type: str
    target_type: str # 'university', 'department', 'program', 'semester', 'section', 'specific_user'
    target_id: Optional[int] = None

# System settings
class SystemSettingUpdate(BaseModel):
    university_name: Optional[str] = None
    liveness_threshold: Optional[float] = None
    quality_threshold: Optional[float] = None
    blur_threshold: Optional[float] = None
    lighting_min: Optional[int] = None
    lighting_max: Optional[int] = None
    recognition_threshold: Optional[float] = None
    backup_frequency: Optional[str] = None
    allow_unscheduled_lectures: Optional[int] = None

# Password update
class PasswordChangeRequest(BaseModel):
    old_password: str
    new_password: str

# Forgot Password Flow
class ForgotPasswordRequest(BaseModel):
    email: EmailStr

class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp_code: str
    new_password: str

# Schema aliases for backward compatibility with older API endpoints
AnnouncementCreate = NotificationCreate
