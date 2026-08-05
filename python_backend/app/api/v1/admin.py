import uuid
from datetime import datetime, timezone, timedelta, date
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy import func, or_, case
from typing import Optional, List

from ...core.database import get_db
from .auth import AuthenticateUser, log_activity
from ...models.db_models import User, Admin, Teacher, Student, StudentFaceEmbedding, AuditLog, SystemSetting, Invitation, AttendanceDetail, AttendanceSession, SubjectAllocation, Course, LeaveRequest, AttendanceCorrection, NotificationReceiver
from ...schemas.schemas import InvitationCreate, SystemSettingUpdate
from ...services.backup_service import BackupService

router = APIRouter(prefix="/admin", tags=["admin"])

@router.post("/invite")
def send_invitation(
    data: InvitationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Admin enters email/phone to dispatch registration link/OTP."""
    valid_roles = {"teacher", "student"}
    if data.role not in valid_roles:
        raise HTTPException(status_code=400, detail="Only teacher and student can be invited via invitation")
    
    existing_user = db.query(User).filter(User.email == data.email_or_phone, User.is_deleted == 0).first()
    if existing_user:
        raise HTTPException(status_code=400, detail="A user with this email already exists")
    
    existing = db.query(Invitation).filter(
        Invitation.email_or_phone == data.email_or_phone,
        Invitation.status == "pending",
        Invitation.expires_at > datetime.now(timezone.utc)
    ).first()
    
    if existing:
        return {
            "success": True,
            "message": "Resending pending invitation credentials.",
            "token": existing.token,
            "otp_code": existing.otp_code
        }
        
    token = uuid.uuid4().hex
    otp_code = str(uuid.uuid4().int)[:6]
    
    new_invite = Invitation(
        email_or_phone=data.email_or_phone,
        role=data.role,
        token=token,
        otp_code=otp_code,
        expires_at=datetime.now(timezone.utc) + timedelta(hours=48),
        status="pending"
    )
    db.add(new_invite)
    db.commit()
    
    log_activity(db, current_user.id, "Send Invitation", f"Invited {data.role} ({data.email_or_phone}) with OTP {otp_code}")
    
    return {
        "success": True,
        "message": f"Invitation created. Link: /auth/register?token={token}",
        "token": token,
        "otp_code": otp_code
    }

@router.get("/pending-approvals")
def list_pending_registrations(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Fetch profiles of students/teachers awaiting approval."""
    # 1. Teachers pending (User inactive)
    teachers = db.query(Teacher, User).join(User, Teacher.user_id == User.id).filter(User.is_active == 0).all()
    # 2. Students pending approval
    students = db.query(Student, User).join(User, Student.user_id == User.id).filter(
        Student.registration_status == "pending_approval"
    ).all()
    
    teacher_results = []
    for t, u in teachers:
        teacher_results.append({
            "teacher_id": t.id,
            "name": u.name,
            "email": u.email,
            "phone": u.phone,
            "teacher_code": t.teacher_code,
            "department": t.department
        })
        
    student_results = []
    for s, u in students:
        student_results.append({
            "student_id": s.id,
            "name": u.name,
            "email": u.email,
            "roll_number": s.roll_number,
            "program": s.program,
            "department": s.department,
            "semester": s.semester,
            "batch": s.batch
        })
        
    return {
        "success": True,
        "teachers": teacher_results,
        "students": student_results
    }

@router.post("/approve-user")
def approve_user(
    id: int,
    role: str, # 'student' or 'teacher'
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Approve profile and activate registration."""
    if role == "teacher":
        teacher = db.query(Teacher).filter(Teacher.id == id).first()
        if not teacher:
            raise HTTPException(status_code=404, detail="Teacher not found")
        user = db.query(User).filter(User.id == teacher.user_id).first()
        user.is_active = 1
        
    elif role == "student":
        student = db.query(Student).filter(Student.id == id).first()
        if not student:
            raise HTTPException(status_code=404, detail="Student not found")
            
        # Approve all pending face embeddings for student
        db.query(StudentFaceEmbedding).filter(
            StudentFaceEmbedding.student_id == student.id,
            StudentFaceEmbedding.is_approved == 0
        ).update({"is_approved": 1})
        
        student.registration_status = "approved"
        user = db.query(User).filter(User.id == student.user_id).first()
        user.is_active = 1
        
    db.commit()
    log_activity(db, current_user.id, "Approve Registration", f"Approved user registration for ID {id} ({role})")
    return {"success": True, "message": f"{role.capitalize()} registration approved successfully"}

# ─── FACE VERSION MANAGEMENT ────────────────────────────────────
@router.get("/student/{student_id}/face-versions")
def get_face_versions(
    student_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Get face embedding version history for a student."""
    student = db.query(Student).filter(Student.id == student_id).first()
    if not student:
        raise HTTPException(status_code=404, detail="Student not found")

    versions = db.query(
        StudentFaceEmbedding.version,
        StudentFaceEmbedding.is_approved,
        func.count(StudentFaceEmbedding.id).label("frame_count"),
        func.max(StudentFaceEmbedding.created_at).label("created_at")
    ).filter(
        StudentFaceEmbedding.student_id == student_id
    ).group_by(
        StudentFaceEmbedding.version,
        StudentFaceEmbedding.is_approved
    ).order_by(StudentFaceEmbedding.version.desc()).all()

    results = []
    for v, approved, count, ts in versions:
        results.append({
            "version": v,
            "is_approved": approved,
            "frame_count": count,
            "created_at": ts.isoformat() if ts else None
        })

    return {"success": True, "data": results}


@router.post("/student/{student_id}/rollback-face/{version}")
def rollback_face_version(
    student_id: int,
    version: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Rollback student face embeddings to a previous version."""
    student = db.query(Student).filter(Student.id == student_id).first()
    if not student:
        raise HTTPException(status_code=404, detail="Student not found")

    # Verify the target version exists
    target_count = db.query(StudentFaceEmbedding).filter(
        StudentFaceEmbedding.student_id == student_id,
        StudentFaceEmbedding.version == version
    ).count()
    if target_count == 0:
        raise HTTPException(status_code=404, detail=f"Version {version} not found")

    # Delete all embeddings from newer versions
    db.query(StudentFaceEmbedding).filter(
        StudentFaceEmbedding.student_id == student_id,
        StudentFaceEmbedding.version > version
    ).delete(synchronize_session=False)

    # Approve the rolled-back version
    db.query(StudentFaceEmbedding).filter(
        StudentFaceEmbedding.student_id == student_id,
        StudentFaceEmbedding.version == version
    ).update({"is_approved": 1})

    db.commit()
    log_activity(db, current_user.id, "Rollback Face Version",
                 f"Rolled back face embeddings for student {student_id} to v{version}")
    return {"success": True, "message": f"Rolled back to version {version}"}


@router.post("/reject-user")
def reject_user(
    id: int,
    role: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Reject profile request and delete record."""
    if role == "teacher":
        teacher = db.query(Teacher).filter(Teacher.id == id).first()
        if not teacher:
            raise HTTPException(status_code=404, detail="Teacher not found")
        user = db.query(User).filter(User.id == teacher.user_id).first()
        db.delete(user) # Cascades delete teacher
    elif role == "student":
        student = db.query(Student).filter(Student.id == id).first()
        if not student:
            raise HTTPException(status_code=404, detail="Student not found")
        student.registration_status = "rejected"
        user = db.query(User).filter(User.id == student.user_id).first()
        user.is_active = 0
        
    db.commit()
    log_activity(db, current_user.id, "Reject Registration", f"Rejected user registration for ID {id} ({role})")
    return {"success": True, "message": f"{role.capitalize()} registration rejected"}

# ─── BACKUP AND RESTORE ───────────────────────────────────────
@router.post("/backup")
def backup_db(current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))):
    """Create a database SQL backup."""
    result = BackupService.create_backup()
    if not result["success"]:
        raise HTTPException(status_code=500, detail=result["message"])
    return result

@router.post("/restore")
def restore_db(
    filename: str,
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Restore database from backup file."""
    result = BackupService.restore_backup(filename)
    if not result["success"]:
        raise HTTPException(status_code=500, detail=result["message"])
    return result

@router.get("/backups")
def get_backups(current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))):
    """List all available backup files."""
    return {"success": True, "data": BackupService.list_backups()}

# ─── SYSTEM SETTINGS & AI CONFIGURATION ────────────────────────
@router.get("/settings")
def get_settings(db: Session = Depends(get_db)):
    """Fetch configurable AI thresholds and university properties."""
    setting = db.query(SystemSetting).first()
    if not setting:
        setting = SystemSetting()
        db.add(setting)
        db.commit()
        db.refresh(setting)
    columns = [c.name for c in SystemSetting.__table__.columns]
    return {"success": True, "data": {c: getattr(setting, c) for c in columns}}

@router.put("/settings")
def update_settings(
    data: SystemSettingUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["super_admin"]))
):
    """Update settings parameters. (Super Admin authority)."""
    setting = db.query(SystemSetting).first()
    if not setting:
        setting = SystemSetting()
        db.add(setting)
        
    for k, v in data.dict(exclude_unset=True).items():
        setattr(setting, k, v)
        
    db.commit()
    log_activity(db, current_user.id, "Update System Settings", "Modified AI thresholds and parameters")
    return {"success": True, "data": setting}

# ─── AUDIT TRAIL ──────────────────────────────────────────────
@router.get("/audit-logs")
def view_audit_logs(
    limit: int = 100,
    offset: int = 0,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["super_admin", "admin"]))
):
    """Query trail activities."""
    logs = db.query(AuditLog, User.name.label("user_name")).outerjoin(
        User, AuditLog.user_id == User.id
    ).order_by(AuditLog.created_at.desc()).offset(offset).limit(limit).all()
    
    results = []
    for log, name in logs:
        results.append({
            "id": log.id,
            "user_name": name or "System",
            "action": log.action,
            "details": log.details,
            "created_at": log.created_at.isoformat()
        })
    return {"success": True, "data": results}

# ─── MANAGE ADMINS (SUPER ADMIN ONLY) ──────────────────────────
@router.get("/admins")
def list_admins(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["super_admin"]))
):
    """List all secondary admin accounts."""
    admins = db.query(Admin, User).join(User, Admin.user_id == User.id).all()
    results = []
    for a, u in admins:
        results.append({
            "admin_id": a.id,
            "name": u.name,
            "email": u.email,
            "phone": u.phone,
            "employee_id": a.employee_id,
            "department": a.department,
            "is_active": u.is_active
        })
    return {"success": True, "data": results}

@router.post("/create-admin")
def create_admin_account(
    data: dict, # {"name": "...", "email": "...", "password": "...", "employee_id": "..."}
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["super_admin"]))
):
    """Super Admin creates an Admin profile."""
    from ...core.security import get_password_hash
    email = data.get("email")
    password = data.get("password")
    name = data.get("name")
    emp_id = data.get("employee_id")
    
    if not email or not password or not name or not emp_id:
        raise HTTPException(status_code=400, detail="Missing required parameters")
        
    dup = db.query(User).filter(User.email == email).first()
    if dup:
        raise HTTPException(status_code=400, detail="Email already registered")
        
    new_user = User(
        role="admin",
        name=name,
        email=email,
        password_hash=get_password_hash(password),
        is_active=1
    )
    db.add(new_user)
    db.flush()
    
    new_admin = Admin(
        user_id=new_user.id,
        employee_id=emp_id,
        department=data.get("department", "Administration")
    )
    db.add(new_admin)
    db.commit()
    
    log_activity(db, current_user.id, "Create Admin", f"Created secondary admin ID {new_admin.id}")
    return {"success": True, "message": "Admin account created successfully"}


# ─── TEACHERS CRUD ────────────────────────────────────────────
@router.get("/teachers")
def get_teachers(
    search: Optional[str] = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    query = db.query(Teacher, User).join(User, Teacher.user_id == User.id)
    if search:
        search_filter = f"%{search}%"
        query = query.filter(
            or_(
                User.name.like(search_filter),
                User.email.like(search_filter),
                Teacher.teacher_code.like(search_filter)
            )
        )
    teachers = query.order_by(User.name.asc()).all()
    
    results = []
    for t, u in teachers:
        from ...models.db_models import Timetable
        course_count = db.query(Timetable).filter(Timetable.teacher_id == t.id).count()
        results.append({
            "id": t.id,
            "user_id": u.id,
            "teacher_code": t.teacher_code,
            "name": u.name,
            "email": u.email,
            "phone": u.phone,
            "photo": u.photo,
            "is_active": u.is_active,
            "department": t.department,
            "qualification": t.qualification,
            "joining_date": t.joining_date.isoformat() if t.joining_date else None,
            "course_count": course_count
        })
    return {"success": True, "data": results}

@router.post("/teachers")
def create_teacher(
    data: dict,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    from ...core.security import get_password_hash
    name = data.get("name")
    email = data.get("email")
    teacher_code = data.get("teacher_code")
    
    if not name or not email or not teacher_code:
        raise HTTPException(status_code=400, detail="Name, email, and teacher_code are required")
        
    dup = db.query(User).filter(User.email == email).first()
    if dup:
        raise HTTPException(status_code=400, detail="Email already registered")
        
    dup_code = db.query(Teacher).filter(Teacher.teacher_code == teacher_code).first()
    if dup_code:
        raise HTTPException(status_code=400, detail="Teacher code already exists")
        
    new_user = User(
        role="teacher",
        name=name,
        email=email,
        password_hash=get_password_hash("teacher123"),
        phone=data.get("phone"),
        photo=data.get("photo"),
        is_active=1
    )
    db.add(new_user)
    db.flush()
    
    new_teacher = Teacher(
        user_id=new_user.id,
        teacher_code=teacher_code,
        department=data.get("department", "Default"),
        qualification=data.get("qualification"),
        joining_date=date.fromisoformat(data["joining_date"]) if data.get("joining_date") else None
    )
    db.add(new_teacher)
    db.commit()
    log_activity(db, current_user.id, "Create Teacher", f"Created teacher {name} ({teacher_code})")
    return {"success": True, "message": "Teacher created successfully", "teacher_id": new_teacher.id}

@router.put("/teachers/{id}")
def update_teacher(
    id: int,
    data: dict,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    teacher = db.query(Teacher).filter(Teacher.id == id).first()
    if not teacher:
        raise HTTPException(status_code=404, detail="Teacher not found")
        
    user = db.query(User).filter(User.id == teacher.user_id).first()
    
    if "name" in data:
        user.name = data["name"]
    if "email" in data:
        user.email = data["email"]
    if "phone" in data:
        user.phone = data["phone"]
    if "photo" in data:
        user.photo = data["photo"]
    if "is_active" in data:
        user.is_active = data["is_active"]
        
    teacher_fields = ["teacher_code", "department", "qualification"]
    for field in teacher_fields:
        if field in data:
            setattr(teacher, field, data[field])
            
    if "joining_date" in data and data["joining_date"]:
        try:
            teacher.joining_date = date.fromisoformat(data["joining_date"])
        except ValueError:
            pass
            
    db.commit()
    log_activity(db, current_user.id, "Update Teacher", f"Updated teacher ID {id}")
    return {"success": True, "message": "Teacher updated successfully"}

@router.delete("/teachers/{id}")
def delete_teacher(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    teacher = db.query(Teacher).filter(Teacher.id == id).first()
    if not teacher:
        raise HTTPException(status_code=404, detail="Teacher not found")
        
    user = db.query(User).filter(User.id == teacher.user_id).first()
    
    db.delete(teacher)
    if user:
        db.delete(user)
    db.commit()
    log_activity(db, current_user.id, "Delete Teacher", f"Deleted teacher ID {id}")
    return {"success": True, "message": "Teacher deleted successfully"}


# ─── DASHBOARD AGGREGATION ─────────────────────────────────────
@router.get("/dashboard")
def admin_dashboard_data(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    today = date.today()

    # Counts
    total_students = db.query(Student).filter(Student.is_deleted == 0).count()
    total_teachers = db.query(Teacher).filter(Teacher.is_deleted == 0).count()
    total_courses = db.query(Course).filter(Course.is_deleted == 0).count()

    # Live / today's attendance
    open_sessions = db.query(AttendanceSession).filter(
        AttendanceSession.status == "open",
        AttendanceSession.is_deleted == 0
    ).count()

    today_details = db.query(AttendanceDetail).join(
        AttendanceSession, AttendanceDetail.attendance_session_id == AttendanceSession.id
    ).filter(
        AttendanceSession.created_at >= today
    ).count()

    today_present = db.query(AttendanceDetail).join(
        AttendanceSession, AttendanceDetail.attendance_session_id == AttendanceSession.id
    ).filter(
        AttendanceSession.created_at >= today,
        AttendanceDetail.status == "present"
    ).count()

    today_absent = db.query(AttendanceDetail).join(
        AttendanceSession, AttendanceDetail.attendance_session_id == AttendanceSession.id
    ).filter(
        AttendanceSession.created_at >= today,
        AttendanceDetail.status == "absent"
    ).count()

    today_percent = (today_present / today_details * 100) if today_details > 0 else 0.0

    # Monthly attendance trend (last 30 days)
    month_ago = today - timedelta(days=30)
    daily_trend = db.query(
        func.date(AttendanceSession.created_at).label("day"),
        func.count(AttendanceDetail.id).label("total"),
        func.sum(case((AttendanceDetail.status == "present", 1), else_=0)).label("present")
    ).join(
        AttendanceDetail, AttendanceDetail.attendance_session_id == AttendanceSession.id
    ).filter(
        AttendanceSession.created_at >= month_ago
    ).group_by(
        func.date(AttendanceSession.created_at)
    ).order_by(
        func.date(AttendanceSession.created_at)
    ).all()

    trend_data = []
    for row in daily_trend:
        trend_data.append({
            "date": str(row.day),
            "total": row.total,
            "present": row.present or 0,
            "percent": round((row.present or 0) / row.total * 100, 1) if row.total > 0 else 0.0
        })

    # Low attendance students (< 75%)
    low_attendance_students = []
    students = db.query(Student).filter(Student.is_deleted == 0).all()
    for s in students:
        total_marks = db.query(AttendanceDetail).filter(AttendanceDetail.student_id == s.id).count()
        if total_marks == 0:
            continue
        present_marks = db.query(AttendanceDetail).filter(
            AttendanceDetail.student_id == s.id,
            AttendanceDetail.status == "present"
        ).count()
        pct = present_marks / total_marks * 100
        if pct < 75.0:
            user = db.query(User).filter(User.id == s.user_id).first()
            low_attendance_students.append({
                "student_id": s.id,
                "name": user.name if user else "Unknown",
                "roll_number": s.roll_number,
                "total": total_marks,
                "present": present_marks,
                "percent": round(pct, 1)
            })
    low_attendance_students.sort(key=lambda x: x["percent"])

    # Teacher activity (last 7 days)
    week_ago = today - timedelta(days=7)
    teacher_logs = db.query(AuditLog, User.name).join(
        User, AuditLog.user_id == User.id
    ).filter(
        AuditLog.created_at >= week_ago,
        User.role == "teacher"
    ).order_by(AuditLog.created_at.desc()).limit(20).all()

    teacher_activity = []
    for log, name in teacher_logs:
        teacher_activity.append({
            "teacher_name": name,
            "action": log.action,
            "details": log.details,
            "created_at": log.created_at.isoformat() if log.created_at else None
        })

    # AI recognition stats
    ai_marks = db.query(AttendanceDetail).filter(
        AttendanceDetail.method.in_(["face", "offline"]),
        AttendanceDetail.confidence.isnot(None)
    ).all()
    total_ai = len(ai_marks)
    high_conf = sum(1 for m in ai_marks if m.confidence and m.confidence >= 0.8)
    med_conf = sum(1 for m in ai_marks if m.confidence and 0.5 <= m.confidence < 0.8)
    low_conf = sum(1 for m in ai_marks if m.confidence and m.confidence < 0.5)

    # Inactive students (no attendance in last 14 days)
    fourteen_days_ago = today - timedelta(days=14)
    active_student_ids = db.query(AttendanceDetail.student_id).join(
        AttendanceSession, AttendanceDetail.attendance_session_id == AttendanceSession.id
    ).filter(
        AttendanceSession.created_at >= fourteen_days_ago
    ).distinct().all()
    active_ids = {r[0] for r in active_student_ids}
    inactive_students = []
    all_students = db.query(Student, User).join(User, Student.user_id == User.id).filter(Student.is_deleted == 0).all()
    for s, u in all_students:
        if s.id not in active_ids:
            inactive_students.append({
                "student_id": s.id,
                "name": u.name,
                "roll_number": s.roll_number,
                "email": u.email
            })

    # Pending leave + correction requests
    pending_leaves = db.query(LeaveRequest).filter(LeaveRequest.status == "pending").count()
    pending_corrections = db.query(AttendanceCorrection).filter(AttendanceCorrection.status == "pending").count()

    return {
        "success": True,
        "data": {
            "counts": {
                "students": total_students,
                "teachers": total_teachers,
                "courses": total_courses,
            },
            "live_attendance": {
                "open_sessions": open_sessions,
                "today_total": today_details,
                "today_present": today_present,
                "today_absent": today_absent,
                "today_percent": round(today_percent, 1),
            },
            "monthly_trend": trend_data,
            "low_attendance_students": low_attendance_students[:20],
            "teacher_activity": teacher_activity,
            "ai_stats": {
                "total_recognitions": total_ai,
                "high_confidence": high_conf,
                "medium_confidence": med_conf,
                "low_confidence": low_conf,
                "high_conf_percent": round(high_conf / total_ai * 100, 1) if total_ai > 0 else 0.0,
                "accuracy": round(sum(1 for m in ai_marks if m.status == "present") / total_ai * 100, 1) if total_ai > 0 else 0.0,
            },
            "inactive_students": inactive_students[:20],
            "pending_requests": {
                "leaves": pending_leaves,
                "corrections": pending_corrections,
            }
        }
    }




