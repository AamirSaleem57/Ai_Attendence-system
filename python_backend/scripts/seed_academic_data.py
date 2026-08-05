from app.core.database import SessionLocal
from app.models.db_models import Department, AcademicYear, Program, Semester, Section
from datetime import date

db = SessionLocal()

try:
    if db.query(Department).count() == 0:
        depts = [
            Department(name='Computer Science', code='CS', status='active'),
            Department(name='Software Engineering', code='SE', status='active'),
            Department(name='Electrical Engineering', code='EE', status='active'),
            Department(name='Business Administration', code='BA', status='active'),
        ]
        db.add_all(depts)
        db.flush()
        print(f'Seeded {len(depts)} departments')

    if db.query(AcademicYear).count() == 0:
        years = [
            AcademicYear(name='2024-2025', start_date=date(2024,9,1), end_date=date(2025,8,31), status='active'),
            AcademicYear(name='2025-2026', start_date=date(2025,9,1), end_date=date(2026,8,31), status='active'),
        ]
        db.add_all(years)
        db.flush()
        print(f'Seeded {len(years)} academic years')

    if db.query(Program).count() == 0:
        dept_map = {d.code: d for d in db.query(Department).all()}
        programs = [
            Program(name='BS Computer Science', code='BSCS', department_id=dept_map['CS'].id, duration_semesters=8, status='active'),
            Program(name='MS Computer Science', code='MSCS', department_id=dept_map['CS'].id, duration_semesters=4, status='active'),
            Program(name='BS Software Engineering', code='BSSE', department_id=dept_map['SE'].id, duration_semesters=8, status='active'),
            Program(name='BS Electrical Engineering', code='BSEE', department_id=dept_map['EE'].id, duration_semesters=8, status='active'),
            Program(name='BBA', code='BBA', department_id=dept_map['BA'].id, duration_semesters=8, status='active'),
        ]
        db.add_all(programs)
        db.flush()
        print(f'Seeded {len(programs)} programs')

    if db.query(Semester).count() == 0:
        years = db.query(AcademicYear).all()
        sems = []
        for p in db.query(Program).all():
            for i in range(1, (p.duration_semesters or 8) + 1):
                year = years[i % len(years)]
                sems.append(Semester(
                    semester_name=f'Semester {i}',
                    semester_number=i,
                    program_id=p.id,
                    academic_year_id=year.id,
                    start_date=date(2025, ((i-1)*6 % 12) + 1, 1),
                    end_date=date(2025, ((i-1)*6 % 12) + 6, 1),
                    status='active'
                ))
        db.add_all(sems)
        db.flush()
        print(f'Seeded {len(sems)} semesters')

    if db.query(Section).count() == 0:
        secs = []
        for s in db.query(Semester).all():
            for sec_name in ['A', 'B']:
                secs.append(Section(name=sec_name, semester_id=s.id, status='active'))
        db.add_all(secs)
        print(f'Seeded {len(secs)} sections')

    db.commit()
    print('All academic data seeded successfully')
except Exception as e:
    db.rollback()
    print(f'Error: {e}')
finally:
    db.close()
