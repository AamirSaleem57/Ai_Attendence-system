import sys, random
sys.path.insert(0, '.')
from datetime import datetime, date, time, timedelta
from app.core.database import SessionLocal
from app.models.db_models import (
    User, Teacher, Student, Subject, SubjectAllocation, StudentEnrollment,
    Timetable, Lecture, AttendanceSession, AttendanceDetail, Semester, Section,
    AcademicYear, Department, Program, Classroom
)
from sqlalchemy import text

db = SessionLocal()
try:
    # Clean existing attendance data
    db.execute(text('DELETE FROM attendance_details'))
    db.execute(text('DELETE FROM attendance_sessions'))
    db.execute(text('DELETE FROM lectures'))
    db.execute(text('DELETE FROM timetable'))
    db.execute(text('DELETE FROM subject_allocations'))
    db.execute(text('DELETE FROM student_enrollments'))
    db.execute(text('DELETE FROM subjects'))
    db.commit()
    print('Cleaned existing data')

    # Get or create a default classroom
    classroom = db.query(Classroom).first()
    if not classroom:
        classroom = Classroom(building='Main', room_number='101', capacity=50, status='active')
        db.add(classroom)
        db.flush()
        print('Created default classroom')

    # Get reference data
    days_map = {1: 'Monday', 2: 'Tuesday', 3: 'Wednesday', 4: 'Thursday',
                5: 'Friday', 6: 'Saturday', 7: 'Sunday'}
    depts = {d.code: d for d in db.query(Department).all()}
    semesters = db.query(Semester).order_by(Semester.id).all()
    sections = db.query(Section).all()
    year = db.query(AcademicYear).first()
    teachers = db.query(Teacher).all()
    students = db.query(Student).all()

    cs_dept = depts['CS']
    se_dept = depts['SE']
    ee_dept = depts['EE']
    ba_dept = depts['BA']

    admin_user = db.query(User).filter(User.role == 'super_admin').first()

    # ─── CREATE SUBJECTS ────────────────────────────
    subject_defs = [
        # (name, code, credit_hours, dept, prog_suffix)
        ('Data Structures', 'CS201', 3, cs_dept, 3),
        ('Database Systems', 'CS202', 3, cs_dept, 3),
        ('Operating Systems', 'CS301', 3, cs_dept, 5),
        ('Software Engineering', 'SE201', 3, se_dept, 3),
        ('Web Development', 'SE301', 3, se_dept, 5),
        ('Circuit Analysis', 'EE201', 3, ee_dept, 3),
        ('Digital Logic', 'EE202', 3, ee_dept, 3),
        ('Principles of Management', 'BA201', 3, ba_dept, 3),
        ('Financial Accounting', 'BA301', 3, ba_dept, 5),
        ('AI Fundamentals', 'CS401', 3, cs_dept, 7),
    ]

    created_subjects = []
    for name, code, credits, dept, sem_num in subject_defs:
        # Find the semester for this program
        prog = db.query(Program).filter(Program.department_id == dept.id).first()
        sem = db.query(Semester).filter(
            Semester.program_id == prog.id,
            Semester.semester_number == sem_num
        ).first()
        if not sem:
            sem = db.query(Semester).filter(Semester.program_id == prog.id).first()
        subj = Subject(
            name=name, code=code, credit_hours=credits,
            department_id=dept.id, program_id=prog.id,
            semester_id=sem.id, status='active'
        )
        db.add(subj)
        db.flush()
        created_subjects.append(subj)
        print(f'Subject: {name} ({code})')

    # ─── SUBJECT ALLOCATIONS (assign teachers) ──────
    allocations = []
    for i, subj in enumerate(created_subjects):
        teacher = teachers[i % len(teachers)]
        sec = sections[i % len(sections)]
        alloc = SubjectAllocation(
            subject_id=subj.id, section_id=sec.id,
            teacher_id=teacher.id, academic_year_id=year.id,
            status='active'
        )
        db.add(alloc)
        db.flush()
        allocations.append(alloc)
        print(f'Allocation: {subj.name} -> {teacher.user.name} (Section {sec.name})')

    # ─── STUDENT ENROLLMENTS ────────────────────────
    for student in students:
        # Enroll in subjects matching the student's department
        dept_subjects = [s for s in created_subjects if s.department_id == student.department_id]
        for subj in dept_subjects[:2]:  # 2 subjects per student
            enroll = StudentEnrollment(
                student_id=student.id, subject_id=subj.id, status='active'
            )
            db.add(enroll)
        print(f'Enrolled {student.user.name} in {len(dept_subjects[:2])} subjects')

    # ─── TIMETABLE + LECTURES + ATTENDANCE ─────────────────
    today = date.today()
    statuses = ['present', 'present', 'present', 'present', 'absent', 'present', 'late']
    days_covered = 14  # 2 weeks of attendance data

    for d in range(days_covered):
        att_date = today - timedelta(days=d)
        if att_date.weekday() >= 5:  # Skip weekends
            continue

        for alloc in allocations:
            # Create a timetable slot
            slot = Timetable(
                subject_allocation_id=alloc.id,
                classroom_id=classroom.id,
                day_of_week=days_map[att_date.weekday() + 1],
                start_time=time(8, 0), end_time=time(9, 30)
            )
            db.add(slot)
            db.flush()

            # Create a lecture
            lecture = Lecture(
                timetable_id=slot.id, lecture_number=1,
                lecture_topic='Regular Lecture',
                lecture_date=att_date,
                lecture_duration=90, status='completed'
            )
            db.add(lecture)
            db.flush()

            # Create a session
            session = AttendanceSession(
                lecture_id=lecture.id,
                start_time=datetime.combine(att_date, time(8, 0)),
                end_time=datetime.combine(att_date, time(9, 30)),
                status='closed'
            )
            db.add(session)
            db.flush()

            # Get students for this allocation's section + department
            sec = db.query(Section).filter(Section.id == alloc.section_id).first()
            dept_subj = db.query(Subject).filter(Subject.id == alloc.subject_id).first()
            section_students = db.query(Student).filter(
                Student.section_id == sec.id,
                Student.department_id == dept_subj.department_id
            ).all()

            for student in section_students:
                att_status = random.choice(statuses)
                detail = AttendanceDetail(
                    attendance_session_id=session.id,
                    student_id=student.id,
                    course_id=alloc.subject_id,
                    date=att_date,
                    time_in=time(8, random.randint(0, 30)),
                    status=att_status,
                    marked_by=admin_user.id if admin_user else 1,
                    method='manual',
                    remarks='Demo attendance record'
                )
                db.add(detail)

    db.commit()
    print(f'\nSeeded {days_covered} days of attendance data')
    print('Done!')

except Exception as e:
    db.rollback()
    print(f'Error: {e}')
finally:
    db.close()
