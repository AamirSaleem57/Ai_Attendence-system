import sys
sys.path.insert(0, '.')
from app.core.database import SessionLocal
from app.models.db_models import User, Teacher, Student, Department, Program, Semester, Section, AcademicYear
from app.core.security import get_password_hash
from datetime import date

db = SessionLocal()
try:
    departments = {d.name: d for d in db.query(Department).all()}
    programs = db.query(Program).all()
    semesters = db.query(Semester).all()
    sections = db.query(Section).all()
    years = db.query(AcademicYear).all()

    cs_dept = departments.get('Computer Science')
    se_dept = departments.get('Software Engineering')
    ee_dept = departments.get('Electrical Engineering')
    ba_dept = departments.get('Business Administration')

    teacher_pw = get_password_hash('teacher123')
    student_pw = get_password_hash('student123')

    # ─── 5 TEACHERS ───────────────────────────────────
    teacher_data = [
        ('Dr. Ahmed Khan', 'ahmed@school.com', 'TCH001', cs_dept.id, 'PhD Computer Science'),
        ('Prof. Sara Ali', 'sara@school.com', 'TCH002', se_dept.id, 'MS Software Engineering'),
        ('Mr. Usman Riaz', 'usman@school.com', 'TCH003', ee_dept.id, 'MS Electrical Engineering'),
        ('Ms. Fatima Zahra', 'fatima@school.com', 'TCH004', ba_dept.id, 'MBA'),
        ('Dr. Bilal Hassan', 'bilal@school.com', 'TCH005', cs_dept.id, 'PhD Artificial Intelligence'),
    ]

    for i, (name, email, code, dept_id, qual) in enumerate(teacher_data):
        existing = db.query(User).filter(User.email == email).first()
        if existing:
            print(f'Teacher {email} already exists, skipping')
            continue
        user = User(
            role='teacher', name=name, email=email,
            password_hash=teacher_pw, is_active=1
        )
        db.add(user)
        db.flush()
        teacher = Teacher(
            user_id=user.id, teacher_code=code,
            department_id=dept_id, qualification=qual,
            joining_date=date(2023, 9, 1)
        )
        db.add(teacher)
        print(f'Created teacher: {name} ({email})')

    # ─── 10 STUDENTS ──────────────────────────────────
    sem1 = semesters[0] if semesters else None
    sec_a = next((s for s in sections if s.name == 'A'), sections[0] if sections else None)
    year = years[0] if years else None

    student_data = [
        ('Ali Hassan', 'ali.h@school.com', 'STU001', '2021-CS-001', cs_dept, 'male'),
        ('Bisma Tariq', 'bisma@school.com', 'STU002', '2021-CS-002', cs_dept, 'female'),
        ('Hamza Ali', 'hamza@school.com', 'STU003', '2021-SE-001', se_dept, 'male'),
        ('Dania Noor', 'dania@school.com', 'STU004', '2021-SE-002', se_dept, 'female'),
        ('Ehsan Ullah', 'ehsan@school.com', 'STU005', '2021-EE-001', ee_dept, 'male'),
        ('Fariha Khan', 'fariha@school.com', 'STU006', '2021-EE-002', ee_dept, 'female'),
        ('Ghulam Mustafa', 'ghulam@school.com', 'STU007', '2021-BA-001', ba_dept, 'male'),
        ('Hira Batool', 'hira@school.com', 'STU008', '2021-BA-002', ba_dept, 'female'),
        ('Ibrar Hussain', 'ibrar@school.com', 'STU009', '2021-CS-003', cs_dept, 'male'),
        ('Javeria Kamran', 'javeria@school.com', 'STU010', '2021-SE-003', se_dept, 'female'),
    ]

    for name, email, code, roll, dept, gender in student_data:
        existing = db.query(User).filter(User.email == email).first()
        if existing:
            print(f'Student {email} already exists, skipping')
            continue

        # Find program for this department
        prog = next((p for p in programs if p.department_id == dept.id), programs[0])

        # Find semester for this program
        sem = next((s for s in semesters if s.program_id == prog.id), semesters[0])

        user = User(
            role='student', name=name, email=email,
            password_hash=student_pw, is_active=1
        )
        db.add(user)
        db.flush()

        student = Student(
            user_id=user.id, student_code=code, roll_number=roll,
            father_name='Guardian',
            department_id=dept.id, program_id=prog.id,
            academic_year_id=year.id if year else 1,
            semester_id=sem.id if sem else 1,
            section_id=sec_a.id if sec_a else 1,
            batch='2021-2025', gender='male' if name.split()[0][-1] not in 'aai' else 'female',
            registration_status='approved'
        )
        db.add(student)
        print(f'Created student: {name} ({email})')

    db.commit()
    print('\n=== DEMO CREDENTIALS ===')
    print('Teachers (password: teacher123):')
    for _, email, code, _, _ in teacher_data:
        print(f'  {email}  |  {code}')
    print('\nStudents (password: student123):')
    for name, email, code, roll, _, gender in student_data:
        print(f'  {email}  |  {roll}')

except Exception as e:
    db.rollback()
    print(f'Error: {e}')
finally:
    db.close()
