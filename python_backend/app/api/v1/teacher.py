import os
import base64
import json
from datetime import datetime, date, time, timedelta
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, status, Request
from sqlalchemy.orm import Session
from sqlalchemy import func

from ...core.database import get_db
from ...core.security import sanitize_text, sanitize_dict
from ...core.security_middleware import limiter, get_client_ip, get_recognize_rate_key
from .auth import AuthenticateUser, log_activity
from ...models.db_models import (
    User, Teacher, Student, Course, StudentEnrollment, Timetable, Attendance,
    AttendanceCorrection, Announcement, Assignment, AssignmentSubmission,
    SystemSetting, LeaveRequest, SubjectAllocation, Notification,
    AttendanceSession, AttendanceDetail, Lecture, NotificationReceiver
)
from ...schemas.schemas import (
    AssignmentCreate, AnnouncementCreate, CorrectionReview,
    NotificationCreate
)
from ...services.ai_engine import ai_face_engine
from ...services.notify_service import notify_service
from ...core.config import settings

router = APIRouter(prefix="/teacher", tags=["teacher"])

# Helper to verify teacher profile
def get_teacher_profile(user: User, db: Session) -> Teacher:
    teacher = db.query(Teacher).filter(Teacher.user_id == user.id).first()
    if not teacher:
        raise HTTPException(status_code=404, detail="Teacher profile not found")
    return teacher

@router.put("/profile")
def update_teacher_profile(
    data: dict,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    user = db.query(User).filter(User.id == current_user.id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if "name" in data and data["name"]:
        user.name = sanitize_text(str(data["name"]))
    if "phone" in data and data["phone"]:
        user.phone = sanitize_text(str(data["phone"]))
    if "qualification" in data and data["qualification"]:
        teacher = db.query(Teacher).filter(Teacher.user_id == current_user.id).first()
        if teacher:
            teacher.qualification = sanitize_text(str(data["qualification"]))
    db.commit()
    return {"success": True, "message": "Profile updated"}

def _get_teacher_profile(current_user, db):
    teacher = db.query(Teacher).filter(Teacher.user_id == current_user.id).first()
    if not teacher:
        raise HTTPException(status_code=404, detail="Teacher profile not found")
    return teacher

@router.get("/profile")
def get_teacher_profile_route(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    teacher = _get_teacher_profile(current_user, db)
    return {
        "user_id": current_user.id,
        "teacher_id": teacher.id,
        "name": current_user.name,
        "email": current_user.email,
        "phone": current_user.phone,
        "photo": current_user.photo,
        "teacher_code": teacher.teacher_code,
        "department": teacher.department,
        "qualification": teacher.qualification,
        "joining_date": teacher.joining_date,
        "is_active": current_user.is_active
    }

@router.get("/timetable")
def get_timetable(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """Retrieve weekly lecture schedule slots for teacher."""
    teacher = get_teacher_profile(current_user, db)
    slots = db.query(Timetable, Course.name.label("course_name"), Course.code.label("course_code")).join(
        Course, Timetable.course_id == Course.id
    ).filter(Timetable.teacher_id == teacher.id, Timetable.is_active == 1).all()
    
    results = []
    for s, c_name, c_code in slots:
        results.append({
            "id": s.id,
            "course_id": s.course_id,
            "course_name": c_name,
            "course_code": c_code,
            "day_of_week": s.day_of_week,
            "start_time": s.start_time.isoformat(),
            "end_time": s.end_time.isoformat(),
            "room": s.room,
            "session": s.session
        })
    return {"success": True, "data": results}

@router.get("/courses")
def get_courses(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """List all subjects/courses assigned to teacher in timetable."""
    teacher = get_teacher_profile(current_user, db)
    courses = db.query(Course).join(Timetable, Timetable.course_id == Course.id).filter(
        Timetable.teacher_id == teacher.id
    ).distinct().all()
    return {"success": True, "data": courses}

@router.get("/students")
def get_students(
    course_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """List all students enrolled in a specific subject course."""
    students = db.query(Student, User.name, User.email, User.phone, User.photo).join(
        User, Student.user_id == User.id
    ).join(
        Enrollment, Enrollment.student_id == Student.id
    ).filter(Enrollment.course_id == course_id).all()
    
    results = []
    for s, name, email, phone, photo in students:
        results.append({
            "student_id": s.id,
            "name": name,
            "email": email,
            "phone": phone,
            "photo": photo,
            "student_code": s.student_code,
            "roll_number": s.roll_number,
            "program": s.program,
            "semester": s.semester,
            "section": s.section,
            "batch": s.batch
        })
    return {"success": True, "data": results}

@router.post("/recognize-classroom-face")
@limiter.limit(settings.RATE_LIMIT_RECOGNIZE, key_func=get_recognize_rate_key)
def recognize_classroom_face(
    data: dict,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """
    Multi-face classroom recognition. Accepts one image, detects ALL faces,
    matches each against enrolled student embeddings, marks attendance.
    Returns array of per-face results.
    """
    image_base64 = data.get("image_base64")
    course_id = data.get("course_id")
    gps_location = data.get("gps_location")
    device_info = data.get("device_info")

    if not image_base64 or not course_id:
        raise HTTPException(status_code=400, detail="image_base64 and course_id required")

    # Get enrolled student IDs for this course
    enrolled_students = db.query(Student.id).join(
        StudentEnrollment, StudentEnrollment.student_id == Student.id
    ).filter(StudentEnrollment.subject_id == course_id).all()
    enrolled_ids = {s[0] for s in enrolled_students}

    if not enrolled_ids:
        return {"success": True, "status": "unknown", "message": "No students enrolled in this course"}

    try:
        results = ai_face_engine.recognize_multiple_faces(image_base64, db)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"AI Engine error: {str(e)}")

    ip_addr = request.client.host if request.client else "Unknown"
    today_date = date.today()
    now_time = datetime.now().time()

    recognized = []
    for r in results:
        if r["success"] and r["student_id"]:
            sid = r["student_id"]
            if sid not in enrolled_ids:
                r["status"] = "not_enrolled"
                r["attendance_status"] = None
                recognized.append(r)
                continue

            # Check existing attendance for today
            existing = db.query(Attendance).filter(
                Attendance.student_id == sid,
                Attendance.course_id == course_id,
                Attendance.date == today_date
            ).first()

            if existing:
                r["attendance_status"] = existing.status
                r["status"] = "already_marked"
            else:
                new_att = Attendance(
                    student_id=sid,
                    course_id=course_id,
                    date=today_date,
                    time_in=now_time,
                    status="present",
                    marked_by=current_user.id,
                    method="face",
                    confidence=r["confidence"] / 100.0,
                    captured_image=image_base64[:100],
                    device_info=device_info,
                    ip_address=ip_addr,
                    gps_location=gps_location,
                    ai_version=settings.AI_VERSION
                )
                db.add(new_att)
                r["attendance_status"] = "present"
                r["status"] = "marked"

            recognized.append(r)
        else:
            r["status"] = "unknown"
            r["attendance_status"] = None
            recognized.append(r)

    db.commit()
    log_activity(db, current_user.id, "Classroom Multi-Face Recognition",
                 f"Recognized {sum(1 for r in recognized if r.get('attendance_status') in ('present','already_marked'))} faces for course {course_id}")

    return {
        "success": True,
        "total_faces": len(results),
        "marked_count": sum(1 for r in recognized if r.get("status") == "marked"),
        "results": recognized
    }

@router.post("/mark-attendance-manual")
def mark_attendance_manual(
    data: dict, # {"student_id": 1, "course_id": 1, "status": "present", "reason": "Camera broke"}
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """Emergency manual marking. Requires a reason parameter and registers audit logs."""
    student_id = data.get("student_id")
    course_id = data.get("course_id")
    status_str = data.get("status")
    reason = data.get("reason")
    
    if not student_id or not course_id or not status_str or not reason:
        raise HTTPException(status_code=400, detail="student_id, course_id, status, and reason required")
        
    student = db.query(Student).filter(Student.id == student_id).first()
    if not student:
        raise HTTPException(status_code=404, detail="Student not found")
        
    today_date = date.today()
    existing = db.query(Attendance).filter(
        Attendance.student_id == student_id,
        Attendance.course_id == course_id,
        Attendance.date == today_date
    ).first()
    
    if existing:
        old_status = existing.status
        existing.status = status_str
        existing.remarks = f"Manual adjustment: {reason}"
        existing.marked_by = current_user.id
        existing.method = "manual"
    else:
        old_status = "none"
        new_att = Attendance(
            student_id=student_id,
            course_id=course_id,
            date=today_date,
            time_in=datetime.now().time(),
            status=status_str,
            marked_by=current_user.id,
            method="manual",
            remarks=f"Manual marking: {reason}"
        )
        db.add(new_att)
        
    db.commit()
    log_activity(
        db, 
        current_user.id, 
        "Manual Attendance Marking", 
        f"Updated Student ID {student_id} course {course_id} status from {old_status} to {status_str}. Reason: {reason}"
    )
    
    return {"success": True, "message": "Manual attendance updated and logged."}

@router.get("/correction-requests")
def get_corrections(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """Retrieve correction requests relating to subjects the teacher manages."""
    teacher = get_teacher_profile(current_user, db)
    
    # Courses this teacher teaches
    courses = db.query(Timetable.course_id).filter(Timetable.teacher_id == teacher.id).all()
    course_ids = [c[0] for c in courses]
    
    if not course_ids:
        return {"success": True, "data": []}
        
    corrections = db.query(
        AttendanceCorrection, Student.roll_number, User.name, Course.name.label("course_name")
    ).join(
        Student, AttendanceCorrection.student_id == Student.id
    ).join(
        User, Student.user_id == User.id
    ).join(
        Course, AttendanceCorrection.course_id == Course.id
    ).filter(AttendanceCorrection.course_id.in_(course_ids)).all()
    
    results = []
    for c, roll, name, c_name in corrections:
        results.append({
            "id": c.id,
            "student_name": name,
            "roll_number": roll,
            "course_name": c_name or "Unknown",
            "date": c.date.isoformat() if c.date else None,
            "requested_status": c.requested_status,
            "reason": c.reason,
            "attachment_path": c.attachment_path,
            "status": c.status,
            "remarks": c.remarks,
            "created_at": c.created_at.isoformat() if c.created_at else None
        })
        
    return {"success": True, "data": results}

@router.post("/review-correction")
def review_correction(
    id: int,
    data: CorrectionReview,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """Approve, Reject, or Forward to Admin the student's correction request."""
    correction = db.query(AttendanceCorrection).filter(AttendanceCorrection.id == id).first()
    if not correction:
        raise HTTPException(status_code=404, detail="Correction request not found")
        
    correction.status = data.status
    correction.remarks = data.remarks
    correction.reviewed_by = current_user.id
    
    # If approved, update the actual attendance detail row
    if data.status == "approved":
        detail = db.query(AttendanceDetail).filter(
            AttendanceDetail.id == correction.attendance_detail_id
        ).first()
        
        if detail:
            detail.status = correction.requested_status
            detail.remarks = f"Approved correction: {data.remarks or ''}"
            detail.marked_by = current_user.id
            
    db.commit()
    log_activity(db, current_user.id, "Review Correction Request", f"Set correction request {id} to {data.status}")
    return {"success": True, "message": f"Request status updated to {data.status}"}
@router.post("/upload-assignment")
def upload_assignment(
    data: AssignmentCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """Publish a course assignment with optional file attachment. Dispatches notification."""
    teacher = get_teacher_profile(current_user, db)

    alloc = db.query(SubjectAllocation).filter(
        SubjectAllocation.id == data.subject_allocation_id,
        SubjectAllocation.is_deleted == 0
    ).first()
    if not alloc:
        raise HTTPException(status_code=404, detail="Subject allocation not found")

    file_url = None
    if data.file_base64 and data.file_name:
        try:
            file_bytes = base64.b64decode(data.file_base64)
            filename = f"assign_{teacher.id}_{int(datetime.now().timestamp())}_{data.file_name}"
            save_path = os.path.join(settings.UPLOAD_DIR, "attachments", filename)
            with open(save_path, "wb") as f:
                f.write(file_bytes)
            file_url = f"/uploads/attachments/{filename}"
        except Exception as e:
            raise HTTPException(status_code=400, detail=f"File save failed: {str(e)}")

    # XSS sanitize
    safe_title = sanitize_text(data.title)
    safe_desc = sanitize_text(data.description)

    new_assign = Assignment(
        subject_allocation_id=data.subject_allocation_id,
        title=safe_title or data.title,
        description=safe_desc or data.description,
        file_path=file_url,
        due_date=data.due_date,
        created_by=current_user.id
    )
    db.add(new_assign)
    db.flush()

    # Dispatch notification to section
    notify_service.dispatch_notification(
        db=db,
        sender_id=current_user.id,
        title=f"New Assignment: {safe_title or data.title}",
        message=safe_desc or data.description or "New assignment posted",
        priority="high",
        notification_type="assignment",
        target_type="section",
        target_id=alloc.section_id
    )

    db.commit()
    log_activity(db, current_user.id, "Upload Assignment",
                 f"Published assignment for allocation {data.subject_allocation_id}")
    return {"success": True, "message": "Assignment published successfully"}


@router.get("/assignments")
def get_assignments(
    subject_allocation_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """List assignments for a subject allocation."""
    assigns = db.query(Assignment).filter(
        Assignment.subject_allocation_id == subject_allocation_id,
        Assignment.is_deleted == 0
    ).order_by(Assignment.created_at.desc()).all()

    results = []
    for a in assigns:
        sub_count = db.query(AssignmentSubmission).filter(
            AssignmentSubmission.assignment_id == a.id,
            AssignmentSubmission.is_deleted == 0
        ).count()
        results.append({
            "id": a.id,
            "title": a.title,
            "description": a.description,
            "file_path": a.file_path,
            "due_date": a.due_date.isoformat() if a.due_date else None,
            "status": a.status,
            "submission_count": sub_count,
            "created_at": a.created_at.isoformat() if a.created_at else None,
        })
    return {"success": True, "data": results}


@router.get("/assignments/{id}/submissions")
def view_submissions(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """View all student submissions for an assignment."""
    assignment = db.query(Assignment).filter(Assignment.id == id, Assignment.is_deleted == 0).first()
    if not assignment:
        raise HTTPException(status_code=404, detail="Assignment not found")

    subs = db.query(AssignmentSubmission, Student, User).join(
        Student, AssignmentSubmission.student_id == Student.id
    ).join(
        User, Student.user_id == User.id
    ).filter(
        AssignmentSubmission.assignment_id == id,
        AssignmentSubmission.is_deleted == 0
    ).all()

    results = []
    for sub, stud, user in subs:
        results.append({
            "submission_id": sub.id,
            "student_id": stud.id,
            "student_name": user.name,
            "roll_number": stud.roll_number,
            "file_path": sub.file_path,
            "submitted_at": sub.submitted_at.isoformat() if sub.submitted_at else None,
            "remarks": sub.remarks,
        })
    return {"success": True, "data": results}


@router.post("/post-announcement")
def post_announcement(
    data: NotificationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """Publish announcement. Dispatches via NotificationService."""
    # XSS sanitize
    safe_title = sanitize_text(data.title)
    safe_message = sanitize_text(data.message)
    notif_id = notify_service.dispatch_notification(
        db=db,
        sender_id=current_user.id,
        title=safe_title or data.title,
        message=safe_message or data.message,
        priority=data.priority or "medium",
        notification_type="announcement",
        target_type=data.target_type,
        target_id=data.target_id
    )
    log_activity(db, current_user.id, "Post Announcement",
                 f"Published announcement: {data.title} (notification #{notif_id})")
    return {"success": True, "message": "Announcement posted successfully", "notification_id": notif_id}

@router.get("/leave-requests")
def view_leaves(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """View leave requests of students for teacher's review."""
    teacher = get_teacher_profile(current_user, db)
    # Fetch student leave applications
    leaves = db.query(LeaveRequest, Student.roll_number, User.name).join(
        User, LeaveRequest.user_id == User.id
    ).join(
        Student, Student.user_id == User.id
    ).all()
    
    results = []
    for l, roll, name in leaves:
        results.append({
            "id": l.id,
            "student_name": name,
            "roll_number": roll,
            "start_date": l.start_date.isoformat(),
            "end_date": l.end_date.isoformat(),
            "reason": l.reason,
            "status": l.status,
            "created_at": l.created_at.isoformat()
        })
    return {"success": True, "data": results}

@router.post("/review-leave")
def review_leave(
    id: int,
    status_str: str, # 'approved', 'rejected'
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    """Approve or reject a leave request."""
    leave = db.query(LeaveRequest).filter(LeaveRequest.id == id).first()
    if not leave:
        raise HTTPException(status_code=404, detail="Leave request not found")
        
    leave.status = status_str
    leave.approved_by = current_user.id
    
    # If approved, automatically update student's attendance records in that date range to 'leave_approved'
    if status_str == "approved":
        student = db.query(Student).filter(Student.user_id == leave.user_id).first()
        if student:
            # Check enrolled courses
            enrolls = db.query(Enrollment.course_id).filter(Enrollment.student_id == student.id).all()
            course_ids = [e[0] for e in enrolls]
            
            # Traverse dates
            curr = leave.start_date
            while curr <= leave.end_date:
                for c_id in course_ids:
                    existing = db.query(Attendance).filter(
                        Attendance.student_id == student.id,
                        Attendance.course_id == c_id,
                        Attendance.date == curr
                    ).first()
                    
                    if existing:
                        existing.status = "leave_approved"
                    else:
                        new_att = Attendance(
                            student_id=student.id,
                            course_id=c_id,
                            date=curr,
                            status="leave_approved",
                            marked_by=current_user.id,
                            remarks="Automatic mapping via approved Leave Request"
                        )
                        db.add(new_att)
                curr += timedelta(days=1)
            
    db.commit()
    log_activity(db, current_user.id, "Review Leave Request", f"Set leave request {id} to {status_str}")
    return {"success": True, "message": f"Leave request status set to {status_str}"}


# ─── TEACHER DASHBOARD AGGREGATION ─────────────────────────────
@router.get("/dashboard")
def teacher_dashboard_data(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher"]))
):
    teacher = _get_teacher_profile(current_user, db)
    today = date.today()

    # Attendance history (last 7 days)
    week_ago = today - timedelta(days=7)
    sessions = db.query(AttendanceSession).join(
        Lecture, AttendanceSession.lecture_id == Lecture.id
    ).join(
        Timetable, Lecture.timetable_id == Timetable.id
    ).join(
        SubjectAllocation, Timetable.subject_allocation_id == SubjectAllocation.id
    ).filter(
        SubjectAllocation.teacher_id == teacher.id,
        Lecture.lecture_date >= week_ago,
        AttendanceSession.is_deleted == 0
    ).order_by(Lecture.lecture_date.desc(), AttendanceSession.id.desc()).limit(10).all()

    attendance_history = []
    for s in sessions:
        total = db.query(AttendanceDetail).filter(AttendanceDetail.attendance_session_id == s.id).count()
        present = db.query(AttendanceDetail).filter(
            AttendanceDetail.attendance_session_id == s.id,
            AttendanceDetail.status == "present"
        ).count()
        lecture = db.query(Lecture).filter(Lecture.id == s.lecture_id).first()
        attendance_history.append({
            "session_id": s.id,
            "lecture_topic": lecture.lecture_topic if lecture else None,
            "date": lecture.lecture_date.isoformat() if lecture else None,
            "total_students": total,
            "present": present,
            "absent": total - present,
            "percent": round(present / total * 100, 1) if total > 0 else 0.0,
        })

    # Pending leave + correction requests
    pending_leaves = db.query(LeaveRequest).filter(
        LeaveRequest.status == "pending"
    ).count()

    pending_corrections = db.query(AttendanceCorrection).filter(
        AttendanceCorrection.status == "pending"
    ).count()

    # Unread notifications
    unread_count = db.query(NotificationReceiver).filter(
        NotificationReceiver.receiver_id == current_user.id,
        NotificationReceiver.is_read == 0
    ).count()

    return {
        "success": True,
        "data": {
            "attendance_history": attendance_history,
            "pending_requests": {
                "leaves": pending_leaves,
                "corrections": pending_corrections,
                "total": pending_leaves + pending_corrections,
            },
            "unread_notifications": unread_count,
        }
    }
