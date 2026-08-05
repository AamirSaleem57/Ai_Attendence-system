from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List, Optional
from datetime import time, date, datetime
from sqlalchemy import text, or_

from ...core.database import get_db
from .auth import AuthenticateUser, log_activity
from ...models.db_models import (
    User, AcademicYear, Department, Program, Semester, Section, Classroom,
    Subject, Teacher, Student, SubjectAllocation, Timetable, Lecture,
    StudentEnrollment
)
from ...schemas.schemas import (
    AcademicYearCreate, DepartmentCreate, ProgramCreate, SemesterCreate, SectionCreate,
    ClassroomCreate, SubjectCreate, SubjectAllocationCreate, TimetableCreate, LectureCreate
)

router = APIRouter(prefix="/academic", tags=["academic"])

# ─── ACADEMIC YEARS ───────────────────────────────────────────
@router.get("/years")
def get_academic_years(db: Session = Depends(get_db)):
    return db.query(AcademicYear).filter(AcademicYear.is_deleted == 0).all()

@router.post("/years")
def create_academic_year(
    data: AcademicYearCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(AcademicYear).filter(AcademicYear.name == data.name, AcademicYear.is_deleted == 0).first()
    if dup:
        raise HTTPException(status_code=400, detail="Academic year already exists")
        
    new_year = AcademicYear(
        name=data.name,
        start_date=data.start_date,
        end_date=data.end_date,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_year)
    db.commit()
    db.refresh(new_year)
    log_activity(db, current_user.id, "Create Academic Year", f"Created year {data.name}")
    return {"success": True, "data": new_year}

# ─── DEPARTMENTS ──────────────────────────────────────────────
@router.get("/departments")
def get_departments(db: Session = Depends(get_db)):
    return db.query(Department).filter(Department.is_deleted == 0).all()

@router.post("/departments")
def create_department(
    data: DepartmentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(Department).filter(Department.code == data.code, Department.is_deleted == 0).first()
    if dup:
        raise HTTPException(status_code=400, detail="Department code already exists")
        
    new_dept = Department(
        name=data.name,
        code=data.code,
        head_of_department=data.head_of_department,
        description=data.description,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_dept)
    db.commit()
    db.refresh(new_dept)
    log_activity(db, current_user.id, "Create Department", f"Created department {data.code}")
    return {"success": True, "data": new_dept}

@router.put("/departments/{id}")
def update_department(
    id: int,
    data: dict,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dept = db.query(Department).filter(Department.id == id, Department.is_deleted == 0).first()
    if not dept:
        raise HTTPException(status_code=404, detail="Department not found")
        
    for k, v in data.items():
        if hasattr(dept, k) and k not in ["id", "created_at"]:
            setattr(dept, k, v)
    dept.updated_by = current_user.id
    db.commit()
    log_activity(db, current_user.id, "Update Department", f"Updated department ID {id}")
    return {"success": True, "data": dept}

@router.delete("/departments/{id}")
def delete_department(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dept = db.query(Department).filter(Department.id == id, Department.is_deleted == 0).first()
    if not dept:
        raise HTTPException(status_code=404, detail="Department not found")
        
    dept.is_deleted = 1
    dept.updated_by = current_user.id
    db.commit()
    log_activity(db, current_user.id, "Delete Department", f"Soft deleted department ID {id}")
    return {"success": True, "message": "Department deleted successfully"}

# ─── PROGRAMS ─────────────────────────────────────────────────
@router.get("/programs")
def get_programs(department_id: Optional[int] = None, db: Session = Depends(get_db)):
    query = db.query(Program).filter(Program.is_deleted == 0)
    if department_id:
        query = query.filter(Program.department_id == department_id)
    return query.all()

@router.post("/programs")
def create_program(
    data: ProgramCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(Program).filter(Program.code == data.code, Program.is_deleted == 0).first()
    if dup:
        raise HTTPException(status_code=400, detail="Program code already exists")
        
    new_prog = Program(
        department_id=data.department_id,
        name=data.name,
        code=data.code,
        duration_semesters=data.duration_semesters,
        credit_hours=data.credit_hours,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_prog)
    db.commit()
    db.refresh(new_prog)
    log_activity(db, current_user.id, "Create Program", f"Created program {data.code}")
    return {"success": True, "data": new_prog}

# ─── SEMESTERS ────────────────────────────────────────────────
@router.get("/semesters")
def get_semesters(program_id: Optional[int] = None, db: Session = Depends(get_db)):
    query = db.query(Semester).filter(Semester.is_deleted == 0)
    if program_id:
        query = query.filter(Semester.program_id == program_id)
    return query.all()

@router.post("/semesters")
def create_semester(
    data: SemesterCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(Semester).filter(
        Semester.program_id == data.program_id,
        Semester.academic_year_id == data.academic_year_id,
        Semester.semester_number == data.semester_number,
        Semester.is_deleted == 0
    ).first()
    if dup:
        raise HTTPException(status_code=400, detail="Semester number already exists for this program and session")
        
    new_sem = Semester(
        program_id=data.program_id,
        academic_year_id=data.academic_year_id,
        semester_number=data.semester_number,
        semester_name=data.semester_name,
        start_date=data.start_date,
        end_date=data.end_date,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_sem)
    db.commit()
    db.refresh(new_sem)
    log_activity(db, current_user.id, "Create Semester", f"Created semester {data.semester_name}")
    return {"success": True, "data": new_sem}

# ─── SECTIONS ─────────────────────────────────────────────────
@router.get("/sections")
def get_sections(semester_id: Optional[int] = None, db: Session = Depends(get_db)):
    query = db.query(Section).filter(Section.is_deleted == 0)
    if semester_id:
        query = query.filter(Section.semester_id == semester_id)
        
    results = []
    for s in query.all():
        student_count = db.query(Student).filter(Student.section_id == s.id, Student.is_deleted == 0).count()
        results.append({
            "id": s.id,
            "semester_id": s.semester_id,
            "name": s.name,
            "status": s.status,
            "student_count": student_count
        })
    return results

@router.post("/sections")
def create_section(
    data: SectionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(Section).filter(
        Section.semester_id == data.semester_id,
        Section.name == data.name,
        Section.is_deleted == 0
    ).first()
    if dup:
        raise HTTPException(status_code=400, detail="Section name already exists for this semester")
        
    new_sec = Section(
        semester_id=data.semester_id,
        name=data.name,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_sec)
    db.commit()
    db.refresh(new_sec)
    log_activity(db, current_user.id, "Create Section", f"Created section {data.name}")
    return {"success": True, "data": new_sec}

# ─── CLASSROOMS ───────────────────────────────────────────────
@router.get("/classrooms")
def get_classrooms(db: Session = Depends(get_db)):
    return db.query(Classroom).filter(Classroom.is_deleted == 0).all()

@router.post("/classrooms")
def create_classroom(
    data: ClassroomCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(Classroom).filter(
        Classroom.building == data.building,
        Classroom.block == data.block,
        Classroom.room_number == data.room_number,
        Classroom.is_deleted == 0
    ).first()
    if dup:
        raise HTTPException(status_code=400, detail="Classroom already exists")
        
    new_room = Classroom(
        building=data.building,
        block=data.block,
        room_number=data.room_number,
        capacity=data.capacity,
        room_type=data.room_type,
        availability=data.availability,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_room)
    db.commit()
    db.refresh(new_room)
    log_activity(db, current_user.id, "Create Classroom", f"Created room {data.room_number} in {data.building}")
    return {"success": True, "data": new_room}

# ─── SUBJECTS ─────────────────────────────────────────────────
@router.get("/subjects")
def get_subjects(semester_id: Optional[int] = None, db: Session = Depends(get_db)):
    query = db.query(Subject).filter(Subject.is_deleted == 0)
    if semester_id:
        query = query.filter(Subject.semester_id == semester_id)
    return query.all()

@router.post("/subjects")
def create_subject(
    data: SubjectCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(Subject).filter(Subject.code == data.code, Subject.is_deleted == 0).first()
    if dup:
        raise HTTPException(status_code=400, detail="Subject code already exists")
        
    new_sub = Subject(
        name=data.name,
        code=data.code,
        credit_hours=data.credit_hours,
        theory_hours=data.theory_hours,
        lab_hours=data.lab_hours,
        department_id=data.department_id,
        program_id=data.program_id,
        semester_id=data.semester_id,
        description=data.description,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_sub)
    db.commit()
    db.refresh(new_sub)
    log_activity(db, current_user.id, "Create Subject", f"Created subject {data.code}")
    return {"success": True, "data": new_sub}

# ─── SUBJECT ALLOCATIONS ──────────────────────────────────────
@router.get("/allocations")
def get_subject_allocations(teacher_id: Optional[int] = None, section_id: Optional[int] = None, db: Session = Depends(get_db)):
    query = db.query(SubjectAllocation).filter(SubjectAllocation.is_deleted == 0)
    if teacher_id:
        query = query.filter(SubjectAllocation.teacher_id == teacher_id)
    if section_id:
        query = query.filter(SubjectAllocation.section_id == section_id)
    return query.all()

@router.post("/allocations")
def create_subject_allocation(
    data: SubjectAllocationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(SubjectAllocation).filter(
        SubjectAllocation.subject_id == data.subject_id,
        SubjectAllocation.section_id == data.section_id,
        SubjectAllocation.academic_year_id == data.academic_year_id,
        SubjectAllocation.is_deleted == 0
    ).first()
    if dup:
        raise HTTPException(status_code=400, detail="Allocation already exists for this subject, section and session")
        
    new_alloc = SubjectAllocation(
        subject_id=data.subject_id,
        section_id=data.section_id,
        teacher_id=data.teacher_id,
        academic_year_id=data.academic_year_id,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_alloc)
    db.commit()
    db.refresh(new_alloc)
    
    # Auto create default attendance rules for this allocation
    from ...models.db_models import AttendanceRule
    rule = AttendanceRule(
        subject_allocation_id=new_alloc.id,
        created_by=current_user.id
    )
    db.add(rule)
    db.commit()
    
    log_activity(db, current_user.id, "Create Allocation", f"Allocated subject {data.subject_id} to teacher {data.teacher_id}")
    return {"success": True, "data": new_alloc}

# ─── TIMETABLE ────────────────────────────────────────────────
@router.get("/timetable")
def get_timetable(
    teacher_id: Optional[int] = None,
    section_id: Optional[int] = None,
    day_of_week: Optional[str] = None,
    db: Session = Depends(get_db)
):
    query = db.query(Timetable, SubjectAllocation, Subject, Classroom).join(
        SubjectAllocation, Timetable.subject_allocation_id == SubjectAllocation.id
    ).join(
        Subject, SubjectAllocation.subject_id == Subject.id
    ).join(
        Classroom, Timetable.classroom_id == Classroom.id
    ).filter(Timetable.is_deleted == 0)
    
    if teacher_id:
        query = query.filter(SubjectAllocation.teacher_id == teacher_id)
    if section_id:
        query = query.filter(SubjectAllocation.section_id == section_id)
    if day_of_week:
        query = query.filter(Timetable.day_of_week == day_of_week)
        
    results = []
    for t, alloc, sub, room in query.all():
        results.append({
            "id": t.id,
            "subject_allocation_id": t.subject_allocation_id,
            "subject_name": sub.name,
            "subject_code": sub.code,
            "teacher_id": alloc.teacher_id,
            "classroom_id": t.classroom_id,
            "room": f"{room.building} {room.block or ''} Room {room.room_number}",
            "day_of_week": t.day_of_week,
            "start_time": t.start_time.isoformat(),
            "end_time": t.end_time.isoformat(),
            "lecture_type": t.lecture_type,
            "is_active": t.status == "active"
        })
    return {"success": True, "data": results}

@router.post("/timetable")
def create_timetable_slot(
    data: TimetableCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    try:
        sh, sm = map(int, data.start_time.split(":")[:2])
        eh, em = map(int, data.end_time.split(":")[:2])
        st = time(sh, sm)
        et = time(eh, em)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid start_time or end_time format (use HH:MM)")
        
    new_slot = Timetable(
        subject_allocation_id=data.subject_allocation_id,
        classroom_id=data.classroom_id,
        day_of_week=data.day_of_week,
        start_time=st,
        end_time=et,
        lecture_type=data.lecture_type,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_slot)
    db.commit()
    db.refresh(new_slot)
    log_activity(db, current_user.id, "Create Timetable Slot", f"Created timetable slot ID {new_slot.id}")
    return {"success": True, "data": {
        "id": new_slot.id,
        "subject_allocation_id": new_slot.subject_allocation_id,
        "classroom_id": new_slot.classroom_id,
        "day_of_week": new_slot.day_of_week,
        "start_time": new_slot.start_time.isoformat(),
        "end_time": new_slot.end_time.isoformat(),
        "lecture_type": new_slot.lecture_type
    }}

# ─── LECTURES ─────────────────────────────────────────────────
@router.get("/lectures")
def get_lectures(
    timetable_id: Optional[int] = None,
    lecture_date: Optional[str] = None,
    db: Session = Depends(get_db)
):
    query = db.query(Lecture).filter(Lecture.is_deleted == 0)
    if timetable_id:
        query = query.filter(Lecture.timetable_id == timetable_id)
    if lecture_date:
        query = query.filter(Lecture.lecture_date == date.fromisoformat(lecture_date))
    return query.all()

@router.post("/lectures")
def create_lecture(
    data: LectureCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    dup = db.query(Lecture).filter(
        Lecture.timetable_id == data.timetable_id,
        Lecture.lecture_date == data.lecture_date,
        Lecture.is_deleted == 0
    ).first()
    if dup:
        raise HTTPException(status_code=400, detail="Lecture already scheduled for this slot on this date")
        
    new_lec = Lecture(
        timetable_id=data.timetable_id,
        lecture_number=data.lecture_number,
        lecture_topic=data.lecture_topic,
        lecture_date=data.lecture_date,
        lecture_duration=data.lecture_duration,
        status=data.status,
        created_by=current_user.id
    )
    db.add(new_lec)
    db.commit()
    db.refresh(new_lec)
    log_activity(db, current_user.id, "Create Lecture", f"Scheduled lecture {data.lecture_number} on {data.lecture_date}")
    return {"success": True, "data": new_lec}

# ─── STUDENTS ─────────────────────────────────────────────────
@router.get("/students")
def get_students(
    search: Optional[str] = None,
    department_id: Optional[int] = None,
    program_id: Optional[int] = None,
    semester_id: Optional[int] = None,
    section_id: Optional[int] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin", "teacher"]))
):
    query = db.query(Student, User).join(User, Student.user_id == User.id).filter(Student.is_deleted == 0)
    
    if search:
        search_filter = f"%{search}%"
        query = query.filter(
            or_(
                User.name.like(search_filter),
                User.email.like(search_filter),
                Student.student_code.like(search_filter),
                Student.roll_number.like(search_filter)
            )
        )
    if department_id:
        query = query.filter(Student.department_id == department_id)
    if program_id:
        query = query.filter(Student.program_id == program_id)
    if semester_id:
        query = query.filter(Student.semester_id == semester_id)
    if section_id:
        query = query.filter(Student.section_id == section_id)
        
    students = query.order_by(User.name.asc()).all()
    results = []
    for s, u in students:
        course_count = db.query(StudentEnrollment).filter(StudentEnrollment.student_id == s.id, StudentEnrollment.is_deleted == 0).count()
        results.append({
            "id": s.id,
            "user_id": u.id,
            "student_code": s.student_code,
            "roll_number": s.roll_number,
            "name": u.name,
            "email": u.email,
            "phone": u.phone,
            "photo": u.photo,
            "is_active": u.is_active,
            "department_id": s.department_id,
            "program_id": s.program_id,
            "academic_year_id": s.academic_year_id,
            "semester_id": s.semester_id,
            "section_id": s.section_id,
            "batch": s.batch,
            "gender": s.gender,
            "blood_group": s.blood_group,
            "dob": s.dob.isoformat() if s.dob else None,
            "cnic": s.cnic,
            "guardian_name": s.guardian_name,
            "guardian_phone": s.guardian_phone,
            "emergency_contact": s.emergency_contact,
            "address": s.address,
            "registration_status": s.registration_status,
            "course_count": course_count
        })
    return {"success": True, "data": results}


# ─── COURSES / SUBJECTS COMPATIBILITY ENDPOINTS ──────────────────
@router.get("/courses")
def get_courses(db: Session = Depends(get_db)):
    courses = db.query(Subject).filter(Subject.is_deleted == 0).all()
    results = []
    for c in courses:
        student_count = db.query(StudentEnrollment).filter(
            StudentEnrollment.subject_id == c.id,
            StudentEnrollment.is_deleted == 0
        ).count()
        
        # Count timetable slots associated with this course
        schedule_count = db.query(Timetable).join(
            SubjectAllocation, Timetable.subject_allocation_id == SubjectAllocation.id
        ).filter(
            SubjectAllocation.subject_id == c.id,
            Timetable.is_deleted == 0
        ).count()
        
        # Get department name
        dept_name = c.semester.program.department.name if (c.semester and c.semester.program and c.semester.program.department) else (c.department.name if c.department else None)
        
        results.append({
            "id": c.id,
            "name": c.name,
            "code": c.code,
            "description": c.description or "",
            "credits": c.credit_hours,
            "department": dept_name or "General",
            "is_active": c.status == "active",
            "student_count": student_count,
            "schedule_count": schedule_count,
            "created_at": c.created_at.isoformat() if c.created_at else ""
        })
    return {"success": True, "data": results}

@router.post("/courses")
def add_course(
    data: dict,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    name = data.get("name")
    code = data.get("code")
    credits = data.get("credits", 3)
    dept_name = data.get("department") or "General"
    description = data.get("description", "")
    
    if not name or not code:
        raise HTTPException(status_code=400, detail="Course name and code are required")
        
    dup = db.query(Subject).filter(Subject.code == code, Subject.is_deleted == 0).first()
    if dup:
        raise HTTPException(status_code=400, detail="Course code already exists")
        
    # Get or create department
    dept_code = "".join(w[0] for w in dept_name.split() if w).upper()
    if not dept_code:
        dept_code = "GEN"
    dept = db.query(Department).filter(
        or_(Department.name == dept_name, Department.code == dept_code),
        Department.is_deleted == 0
    ).first()
    if not dept:
        dept = Department(name=dept_name, code=dept_code, status="active", created_by=current_user.id)
        db.add(dept)
        db.flush()
        
    # Get or create program
    prog_code = f"BS-{dept.code}"
    prog = db.query(Program).filter(Program.code == prog_code, Program.is_deleted == 0).first()
    if not prog:
        prog = Program(department_id=dept.id, name=f"BS {dept.name}", code=prog_code, status="active", created_by=current_user.id)
        db.add(prog)
        db.flush()
        
    # Get or create academic year
    ay = db.query(AcademicYear).filter(AcademicYear.status == "active", AcademicYear.is_deleted == 0).first()
    if not ay:
        ay = AcademicYear(name="2025-2026", start_date=date(2025, 9, 1), end_date=date(2026, 6, 30), status="active", created_by=current_user.id)
        db.add(ay)
        db.flush()
        
    # Get or create semester
    sem = db.query(Semester).filter(Semester.program_id == prog.id, Semester.academic_year_id == ay.id, Semester.is_deleted == 0).first()
    if not sem:
        sem = Semester(
            program_id=prog.id,
            academic_year_id=ay.id,
            semester_number=1,
            semester_name=f"Semester 1 ({dept.code})",
            start_date=ay.start_date,
            end_date=ay.end_date,
            status="active",
            created_by=current_user.id
        )
        db.add(sem)
        db.flush()
        
    new_sub = Subject(
        name=name,
        code=code,
        credit_hours=credits,
        theory_hours=credits,
        lab_hours=0,
        department_id=dept.id,
        program_id=prog.id,
        semester_id=sem.id,
        description=description,
        status="active",
        created_by=current_user.id
    )
    db.add(new_sub)
    db.commit()
    db.refresh(new_sub)
    log_activity(db, current_user.id, "Create Course", f"Created course {code} ({name})")
    
    return {"success": True, "message": "Course created successfully", "data": {"id": new_sub.id}}

@router.put("/courses/{id}")
def edit_course(
    id: int,
    data: dict,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    sub = db.query(Subject).filter(Subject.id == id, Subject.is_deleted == 0).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Course not found")
        
    name = data.get("name")
    code = data.get("code")
    credits = data.get("credits")
    dept_name = data.get("department")
    description = data.get("description")
    
    if name:
        sub.name = name
    if code:
        # Check uniqueness
        dup = db.query(Subject).filter(Subject.code == code, Subject.id != id, Subject.is_deleted == 0).first()
        if dup:
            raise HTTPException(status_code=400, detail="Course code already exists")
        sub.code = code
    if credits is not None:
        sub.credit_hours = credits
        sub.theory_hours = credits
    if description is not None:
        sub.description = description
        
    if dept_name:
        dept_code = "".join(w[0] for w in dept_name.split() if w).upper()
        if not dept_code:
            dept_code = "GEN"
        dept = db.query(Department).filter(
            or_(Department.name == dept_name, Department.code == dept_code),
            Department.is_deleted == 0
        ).first()
        if not dept:
            dept = Department(name=dept_name, code=dept_code, status="active", created_by=current_user.id)
            db.add(dept)
            db.flush()
        sub.department_id = dept.id
        
    sub.updated_by = current_user.id
    db.commit()
    log_activity(db, current_user.id, "Update Course", f"Updated course ID {id}")
    return {"success": True, "message": "Course updated successfully"}

@router.delete("/courses/{id}")
def delete_course(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    sub = db.query(Subject).filter(Subject.id == id, Subject.is_deleted == 0).first()
    if not sub:
        raise HTTPException(status_code=404, detail="Course not found")
        
    sub.is_deleted = 1
    sub.updated_by = current_user.id
    db.commit()
    log_activity(db, current_user.id, "Delete Course", f"Deleted course ID {id}")
    return {"success": True, "message": "Course deleted successfully"}

