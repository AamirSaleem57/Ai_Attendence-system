from typing import List, Optional, Any
from sqlalchemy.orm import Session
from sqlalchemy import and_, or_
from datetime import date

from .base import BaseRepository
from ..models.db_models import (
    User, AcademicYear, Department, Program, Semester, Section, Classroom,
    Subject, Teacher, Student, SubjectAllocation, Timetable, Lecture,
    AttendanceRule, AttendanceSession, AttendanceDetail, AttendanceCorrection,
    LeaveRequest, Assignment, AssignmentSubmission, ExamSchedule, Holiday,
    Notification, NotificationReceiver, SystemSetting
)

# ─── USER REPOSITORY ───────────────────────────────────────────
class UserRepository(BaseRepository[User]):
    def get_by_email(self, db: Session, email: str) -> Optional[User]:
        return db.query(User).filter(User.email == email, User.is_deleted == 0).first()

    def get_active_users(self, db: Session) -> List[User]:
        return db.query(User).filter(User.is_active == 1, User.is_deleted == 0).all()

# ─── ACADEMIC YEAR REPOSITORY ──────────────────────────────────
class AcademicYearRepository(BaseRepository[AcademicYear]):
    def get_active(self, db: Session) -> Optional[AcademicYear]:
        return db.query(AcademicYear).filter(AcademicYear.status == "active", AcademicYear.is_deleted == 0).first()

# ─── DEPARTMENT REPOSITORY ─────────────────────────────────────
class DepartmentRepository(BaseRepository[Department]):
    def get_by_code(self, db: Session, code: str) -> Optional[Department]:
        return db.query(Department).filter(Department.code == code, Department.is_deleted == 0).first()

    def list_all(self, db: Session) -> List[Department]:
        return db.query(Department).filter(Department.is_deleted == 0).all()

# ─── PROGRAM REPOSITORY ────────────────────────────────────────
class ProgramRepository(BaseRepository[Program]):
    def get_by_code(self, db: Session, code: str) -> Optional[Program]:
        return db.query(Program).filter(Program.code == code, Program.is_deleted == 0).first()

    def get_by_department(self, db: Session, department_id: int) -> List[Program]:
        return db.query(Program).filter(Program.department_id == department_id, Program.is_deleted == 0).all()

# ─── SEMESTER REPOSITORY ───────────────────────────────────────
class SemesterRepository(BaseRepository[Semester]):
    def get_by_program(self, db: Session, program_id: int) -> List[Semester]:
        return db.query(Semester).filter(Semester.program_id == program_id, Semester.is_deleted == 0).all()

    def get_by_number(self, db: Session, program_id: int, num: int) -> Optional[Semester]:
        return db.query(Semester).filter(
            Semester.program_id == program_id,
            Semester.semester_number == num,
            Semester.is_deleted == 0
        ).first()

# ─── SECTION REPOSITORY ────────────────────────────────────────
class SectionRepository(BaseRepository[Section]):
    def get_by_semester(self, db: Session, semester_id: int) -> List[Section]:
        return db.query(Section).filter(Section.semester_id == semester_id, Section.is_deleted == 0).all()

# ─── CLASSROOM REPOSITORY ──────────────────────────────────────
class ClassroomRepository(BaseRepository[Classroom]):
    def get_by_room(self, db: Session, building: str, block: Optional[str], room_number: str) -> Optional[Classroom]:
        query = db.query(Classroom).filter(
            Classroom.building == building,
            Classroom.room_number == room_number,
            Classroom.is_deleted == 0
        )
        if block:
            query = query.filter(Classroom.block == block)
        return query.first()

    def list_available(self, db: Session) -> List[Classroom]:
        return db.query(Classroom).filter(
            Classroom.availability == 1,
            Classroom.status == "active",
            Classroom.is_deleted == 0
        ).all()

# ─── SUBJECT REPOSITORY ────────────────────────────────────────
class SubjectRepository(BaseRepository[Subject]):
    def get_by_code(self, db: Session, code: str) -> Optional[Subject]:
        return db.query(Subject).filter(Subject.code == code, Subject.is_deleted == 0).first()

    def get_by_semester(self, db: Session, semester_id: int) -> List[Subject]:
        return db.query(Subject).filter(Subject.semester_id == semester_id, Subject.is_deleted == 0).all()

# ─── TEACHER REPOSITORY ────────────────────────────────────────
class TeacherRepository(BaseRepository[Teacher]):
    def get_by_code(self, db: Session, code: str) -> Optional[Teacher]:
        return db.query(Teacher).filter(Teacher.teacher_code == code, Teacher.is_deleted == 0).first()

    def get_by_user(self, db: Session, user_id: int) -> Optional[Teacher]:
        return db.query(Teacher).filter(Teacher.user_id == user_id, Teacher.is_deleted == 0).first()

# ─── SUBJECT ALLOCATION REPOSITORY ─────────────────────────────
class SubjectAllocationRepository(BaseRepository[SubjectAllocation]):
    def get_allocations(
        self, db: Session, teacher_id: Optional[int] = None, section_id: Optional[int] = None
    ) -> List[SubjectAllocation]:
        query = db.query(SubjectAllocation).filter(SubjectAllocation.is_deleted == 0)
        if teacher_id:
            query = query.filter(SubjectAllocation.teacher_id == teacher_id)
        if section_id:
            query = query.filter(SubjectAllocation.section_id == section_id)
        return query.all()

# ─── STUDENT REPOSITORY ────────────────────────────────────────
class StudentRepository(BaseRepository[Student]):
    def get_by_code(self, db: Session, code: str) -> Optional[Student]:
        return db.query(Student).filter(Student.student_code == code, Student.is_deleted == 0).first()

    def get_by_roll(self, db: Session, roll: str) -> Optional[Student]:
        return db.query(Student).filter(Student.roll_number == roll, Student.is_deleted == 0).first()

    def get_by_user(self, db: Session, user_id: int) -> Optional[Student]:
        return db.query(Student).filter(Student.user_id == user_id, Student.is_deleted == 0).first()

    def get_by_section(self, db: Session, section_id: int) -> List[Student]:
        return db.query(Student).filter(Student.section_id == section_id, Student.is_deleted == 0).all()

# ─── TIMETABLE REPOSITORY ──────────────────────────────────────
class TimetableRepository(BaseRepository[Timetable]):
    def get_by_allocation(self, db: Session, allocation_id: int) -> List[Timetable]:
        return db.query(Timetable).filter(Timetable.subject_allocation_id == allocation_id, Timetable.is_deleted == 0).all()

# ─── LECTURE REPOSITORY ────────────────────────────────────────
class LectureRepository(BaseRepository[Lecture]):
    def get_by_date(self, db: Session, day: date) -> List[Lecture]:
        return db.query(Lecture).filter(Lecture.lecture_date == day, Lecture.is_deleted == 0).all()

    def get_by_timetable_and_date(self, db: Session, timetable_id: int, day: date) -> Optional[Lecture]:
        return db.query(Lecture).filter(
            Lecture.timetable_id == timetable_id,
            Lecture.lecture_date == day,
            Lecture.is_deleted == 0
        ).first()

# ─── ATTENDANCE REPOSITORIES ───────────────────────────────────
class AttendanceSessionRepository(BaseRepository[AttendanceSession]):
    def get_by_lecture(self, db: Session, lecture_id: int) -> Optional[AttendanceSession]:
        return db.query(AttendanceSession).filter(
            AttendanceSession.lecture_id == lecture_id,
            AttendanceSession.is_deleted == 0
        ).first()

class AttendanceDetailRepository(BaseRepository[AttendanceDetail]):
    def get_student_record(self, db: Session, session_id: int, student_id: int) -> Optional[AttendanceDetail]:
        return db.query(AttendanceDetail).filter(
            AttendanceDetail.attendance_session_id == session_id,
            AttendanceDetail.student_id == student_id,
            AttendanceDetail.is_deleted == 0
        ).first()

    def get_session_records(self, db: Session, session_id: int) -> List[AttendanceDetail]:
        return db.query(AttendanceDetail).filter(
            AttendanceDetail.attendance_session_id == session_id,
            AttendanceDetail.is_deleted == 0
        ).all()

# Instantiate Singletons
user_repo = UserRepository(User)
academic_year_repo = AcademicYearRepository(AcademicYear)
department_repo = DepartmentRepository(Department)
program_repo = ProgramRepository(Program)
semester_repo = SemesterRepository(Semester)
section_repo = SectionRepository(Section)
classroom_repo = ClassroomRepository(Classroom)
subject_repo = SubjectRepository(Subject)
teacher_repo = TeacherRepository(Teacher)
allocation_repo = SubjectAllocationRepository(SubjectAllocation)
student_repo = StudentRepository(Student)
timetable_repo = TimetableRepository(Timetable)
lecture_repo = LectureRepository(Lecture)
att_session_repo = AttendanceSessionRepository(AttendanceSession)
att_detail_repo = AttendanceDetailRepository(AttendanceDetail)
leave_repo = BaseRepository(LeaveRequest)
assignment_repo = BaseRepository(Assignment)
submission_repo = BaseRepository(AssignmentSubmission)
exam_repo = BaseRepository(ExamSchedule)
holiday_repo = BaseRepository(Holiday)
notification_repo = BaseRepository(Notification)
receiver_repo = BaseRepository(NotificationReceiver)
settings_repo = BaseRepository(SystemSetting)
