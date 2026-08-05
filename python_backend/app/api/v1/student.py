import os
import base64
import json
from datetime import datetime, date, timedelta
from typing import Optional, List
from fastapi import APIRouter, Depends, HTTPException, status, Request
from sqlalchemy.orm import Session
from sqlalchemy import func

from ...core.database import get_db
from .auth import AuthenticateUser, log_activity
from ...models.db_models import (
    User, Student, StudentFaceEmbedding, Attendance, Course, Enrollment,
    LeaveRequest, AttendanceCorrection, SystemSetting,
    Assignment, AssignmentSubmission, Announcement, SubjectAllocation,
    Timetable, NotificationReceiver
)
from ...schemas.schemas import PasswordChangeRequest, LeaveRequestCreate, CorrectionCreate, AssignmentSubmissionCreate
from ...services.ai_engine import ai_face_engine
from ...core.config import settings
from ...core.security import encrypt_embedding, sanitize_text, verify_password, get_password_hash
from ...core.security_middleware import limiter, get_client_ip

router = APIRouter(prefix="/student", tags=["student"])

# Helper to verify student profiles
def get_student_profile(user: User, db: Session) -> Student:
    student = db.query(Student).filter(Student.user_id == user.id).first()
    if not student:
        raise HTTPException(status_code=404, detail="Student profile not found")
    return student

@router.get("/profile")
def get_profile(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Retrieve full personal, academic, and registration information."""
    student = get_student_profile(current_user, db)
    
    # Check current active face versions
    face_count = db.query(StudentFaceEmbedding).filter(
        StudentFaceEmbedding.student_id == student.id,
        StudentFaceEmbedding.is_approved == 1
    ).count()
    
    pending_face_count = db.query(StudentFaceEmbedding).filter(
        StudentFaceEmbedding.student_id == student.id,
        StudentFaceEmbedding.is_approved == 0
    ).count()

    return {
        "user_id": current_user.id,
        "student_id": student.id,
        "name": current_user.name,
        "email": current_user.email,
        "phone": current_user.phone,
        "photo": current_user.photo,
        "student_code": student.student_code,
        "roll_number": student.roll_number,
        "father_name": student.father_name,
        "department": student.department,
        "program": student.program,
        "year": student.year,
        "semester": student.semester,
        "section_id": student.section_id,
        "section": student.section,
        "batch": student.batch,
        "gender": student.gender,
        "blood_group": student.blood_group,
        "dob": student.dob,
        "cnic": student.cnic,
        "guardian_name": student.guardian_name,
        "guardian_phone": student.guardian_phone,
        "emergency_contact": student.emergency_contact,
        "address": student.address,
        "registration_status": student.registration_status,
        "registered_embeddings_count": face_count,
        "pending_embeddings_count": pending_face_count,
        "account_status": "active" if current_user.is_active else "inactive"
    }

@router.put("/profile")
def update_profile(
    data: dict,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Allow students to update editable personal details."""
    student = get_student_profile(current_user, db)
    
    # XSS sanitize text fields
    if "name" in data:
        data["name"] = sanitize_text(data["name"])
    if "father_name" in data:
        data["father_name"] = sanitize_text(data["father_name"])
    if "guardian_name" in data:
        data["guardian_name"] = sanitize_text(data["guardian_name"])
    if "emergency_contact" in data:
        data["emergency_contact"] = sanitize_text(data["emergency_contact"])
    if "address" in data:
        data["address"] = sanitize_text(data["address"])
    
    # Update user fields
    if "name" in data:
        current_user.name = data["name"]
    if "phone" in data:
        current_user.phone = data["phone"]
        
    # Update student fields
    editable_fields = [
        "father_name", "blood_group", "guardian_name", 
        "guardian_phone", "emergency_contact", "address"
    ]
    for field in editable_fields:
        if field in data:
            setattr(student, field, data[field])
            
    db.commit()
    log_activity(db, current_user.id, "Profile Update", "Student updated personal profile details")
    return {"success": True, "message": "Profile updated successfully"}

@router.post("/upload-profile-picture")
def upload_profile_picture(
    data: dict, # {"image_base64": "..."}
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Upload or update profile picture for UI display at any time."""
    image_base64 = data.get("image_base64")
    if not image_base64:
        raise HTTPException(status_code=400, detail="image_base64 required")
        
    try:
        # Decode and save to profiles folder
        if "," in image_base64:
            header, image_base64 = image_base64.split(",")
        image_bytes = base64.b64decode(image_base64)
        
        filename = f"profile_{current_user.id}_{int(datetime.now().timestamp())}.jpg"
        save_path = os.path.join(settings.UPLOAD_DIR, "profiles", filename)
        
        with open(save_path, "wb") as f:
            f.write(image_bytes)
            
        # Update user photo link
        current_user.photo = f"/uploads/profiles/{filename}"
        db.commit()
        
        log_activity(db, current_user.id, "Profile Pic Update", "Student updated profile display photo")
        return {"success": True, "photo_url": current_user.photo}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Image upload failed: {str(e)}")

@router.post("/verify-enrollment-frame")
def verify_enrollment_frame(
    data: dict, # {"image_base64": "...", "expected_pose": "front"}
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """
    Quality and Liveness check on a single enrollment frame.
    Returns success status, detected pose, and details.
    """
    image_base64 = data.get("image_base64")
    expected_pose = data.get("expected_pose", "front")
    
    if not image_base64:
        raise HTTPException(status_code=400, detail="image_base64 is required")
        
    try:
        # Decode OpenCV
        img = ai_face_engine.decode_base64_image(image_base64)
        # Quality check
        quality = ai_face_engine.analyze_frame_quality(img)
        
        if not quality["success"]:
            return {
                "success": False,
                "message": quality["message"],
                "metrics": quality.get("metrics")
            }
            
        detected_pose = quality["pose"]
        if expected_pose != "any" and detected_pose != expected_pose:
            return {
                "success": False,
                "message": f"Incorrect pose. Please align for: {expected_pose} (Detected: {detected_pose})"
            }
            
        return {
            "success": True,
            "message": "Quality checks passed",
            "pose": detected_pose,
            "aligned_base64": quality["aligned_base64"],
            "metrics": quality.get("metrics")
        }
    except Exception as e:
        return {"success": False, "message": f"Inference check error: {str(e)}"}

@router.post("/register-face-dataset")
@limiter.limit(settings.RATE_LIMIT_REGISTER, key_func=get_client_ip)
def register_face_dataset(
    data: dict, # {"frames": [{"image_base64": "...", "pose": "front"}, ...]}
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """
    Upload a complete batch of 20-30 face images, verify their embeddings,
    and save them as 'pending_approval' for the admin.
    """
    student = get_student_profile(current_user, db)
    frames = data.get("frames", [])
    
    if len(frames) < 15: # Support slight tolerances, but direct 20-30 preferred
        raise HTTPException(status_code=400, detail="Dataset must contain at least 15 valid multi-pose images")
        
    # Get current face registration version (increments if student updates face)
    current_version = db.query(func.max(StudentFaceEmbedding.version)).filter(
        StudentFaceEmbedding.student_id == student.id
    ).scalar() or 0
    new_version = current_version + 1
    
    saved_embeddings = []
    
    try:
        for idx, frame in enumerate(frames):
            img_b64 = frame.get("image_base64")
            pose = frame.get("pose", "unknown")
            
            # Decode BGR
            img = ai_face_engine.decode_base64_image(img_b64)
            # Detect
            det = ai_face_engine.detect_face(img)
            if not det:
                continue
                
            aligned = ai_face_engine.align_face(img, det["landmarks"])
            
            # Extract ArcFace embedding
            emb = ai_face_engine.extract_embedding(aligned)
            
            # Write to database (default is_approved=0, awaiting admin verification)
            # Embedding serialized as JSON array text
            db_emb = StudentFaceEmbedding(
                student_id=student.id,
                embedding=encrypt_embedding(emb),
                pose=pose,
                version=new_version,
                is_approved=0
            )
            db.add(db_emb)
            saved_embeddings.append(db_emb)
            
        if len(saved_embeddings) == 0:
            raise Exception("Failed to process any valid face embeddings from frames")
            
        # Update student state
        student.registration_status = "pending_approval"
        db.commit()
        
        log_activity(db, current_user.id, "Register Face Dataset", f"Submitted {len(saved_embeddings)} face embeddings for Approval (v{new_version})")
        
        return {
            "success": True,
            "message": f"Successfully enrolled {len(saved_embeddings)} face frames. Awaiting Admin Approval.",
            "version": new_version
        }
    except Exception as e:
        db.rollback()
        raise HTTPException(status_code=500, detail=f"Dataset enrollment failed: {str(e)}")

@router.get("/attendance-analytics")
def get_attendance_analytics(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Retrieve structured analytics (percentage, subject-wise, weekly, monthly, semester totals)."""
    student = get_student_profile(current_user, db)
    
    # Query all attendance records for student
    records = db.query(Attendance, Course.name.label("course_name"), Course.code.label("course_code")).join(
        Course, Attendance.course_id == Course.id
    ).filter(Attendance.student_id == student.id).all()
    
    total = len(records)
    if total == 0:
        return {
            "overall_percentage": 0.0,
            "total_classes": 0,
            "present_classes": 0,
            "subject_wise": {},
            "status_summary": {
                "present": 0, "absent": 0, "late": 0, "excused": 0, 
                "leave_approved": 0, "medical_leave": 0, "holiday": 0, "cancelled": 0
            }
        }
        
    p_count = sum(1 for r in records if r.Attendance.status in ["present", "leave_approved", "medical_leave"])
    l_count = sum(1 for r in records if r.Attendance.status == "late")
    
    # standard calculation (late = 0.5 present)
    overall_percentage = ((p_count + (l_count * 0.5)) / total) * 100
    
    # Subject wise stats
    subj_stats = {}
    for r in records:
        c_code = r.course_code
        if c_code not in subj_stats:
            subj_stats[c_code] = {"name": r.course_name, "total": 0, "present": 0, "late": 0, "absent": 0}
        
        subj_stats[c_code]["total"] += 1
        if r.Attendance.status in ["present", "leave_approved", "medical_leave"]:
            subj_stats[c_code]["present"] += 1
        elif r.Attendance.status == "late":
            subj_stats[c_code]["late"] += 1
        elif r.Attendance.status == "absent":
            subj_stats[c_code]["absent"] += 1
            
    # Calculate percentage for each subject
    for code in subj_stats:
        s_tot = subj_stats[code]["total"]
        s_pres = subj_stats[code]["present"]
        s_late = subj_stats[code]["late"]
        subj_stats[code]["percentage"] = round(((s_pres + (s_late * 0.5)) / s_tot) * 100, 2)
        
    # Status summary
    status_summary = {
        "present": sum(1 for r in records if r.Attendance.status == "present"),
        "absent": sum(1 for r in records if r.Attendance.status == "absent"),
        "late": l_count,
        "excused": sum(1 for r in records if r.Attendance.status == "excused"),
        "leave_approved": sum(1 for r in records if r.Attendance.status == "leave_approved"),
        "medical_leave": sum(1 for r in records if r.Attendance.status == "medical_leave"),
        "holiday": sum(1 for r in records if r.Attendance.status == "holiday"),
        "cancelled": sum(1 for r in records if r.Attendance.status == "cancelled")
    }

    return {
        "overall_percentage": round(overall_percentage, 2),
        "total_classes": total,
        "present_classes": p_count + l_count,
        "status_summary": status_summary,
        "subject_wise": subj_stats
    }

@router.post("/apply-leave")
def apply_leave(
    data: LeaveRequestCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Submit a leave application for approval."""
    new_request = LeaveRequest(
        user_id=current_user.id,
        leave_type=data.leave_type or "personal",
        start_date=data.start_date,
        end_date=data.end_date,
        reason=data.reason,
        status="pending"
    )
    db.add(new_request)
    db.commit()
    
    log_activity(db, current_user.id, "Submit Leave Request", f"Applied leave from {data.start_date} to {data.end_date}")
    return {"success": True, "message": "Leave application submitted successfully"}

@router.get("/leave-requests")
def get_leaves(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Fetch all leave requests for the student."""
    leaves = db.query(LeaveRequest).filter(LeaveRequest.user_id == current_user.id).all()
    return {"success": True, "data": leaves}

@router.post("/correction-request")
def submit_correction(
    data: CorrectionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Request attendance adjustment for a specific class."""
    student = get_student_profile(current_user, db)
    
    file_url = None
    if data.attachment_base64:
        try:
            # Decode file attachment
            file_bytes = base64.b64decode(data.attachment_base64)
            filename = f"correction_{student.id}_{int(datetime.now().timestamp())}.pdf"
            save_path = os.path.join(settings.UPLOAD_DIR, "attachments", filename)
            with open(save_path, "wb") as f:
                f.write(file_bytes)
            file_url = f"/uploads/attachments/{filename}"
        except Exception as e:
            raise HTTPException(status_code=400, detail=f"File upload failed: {str(e)}")

    # Use attendance_detail_id from schema; derive course_id/date via AttendanceDetail if not provided
    from datetime import date as date_type
    course_id_val = None
    date_val = None
    detail = db.query(Attendance).filter(Attendance.id == data.attendance_detail_id).first()
    if detail and detail.session and detail.session.lecture and detail.session.lecture.timetable:
        alloc = detail.session.lecture.timetable.allocation
        course_id_val = alloc.subject_id
        date_val = detail.session.lecture.lecture_date

    new_correction = AttendanceCorrection(
        attendance_detail_id=data.attendance_detail_id,
        student_id=student.id,
        course_id=course_id_val or 0,
        date=date_val or date_type.today(),
        requested_status=data.requested_status,
        reason=data.reason,
        attachment_path=file_url,
        status="pending"
    )
    db.add(new_correction)
    db.commit()
    
    log_activity(db, current_user.id, "Submit Correction Request", f"Submitted correction for detail #{data.attendance_detail_id}")
    return {"success": True, "message": "Attendance correction request submitted to teacher"}

@router.get("/correction-requests")
def get_corrections(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Retrieve all requested correction requests with reviews."""
    student = get_student_profile(current_user, db)
    corrections = db.query(AttendanceCorrection, Course.name.label("course_name")).join(
        Course, AttendanceCorrection.course_id == Course.id
    ).filter(AttendanceCorrection.student_id == student.id).all()
    
    results = []
    for c, c_name in corrections:
        results.append({
            "id": c.id,
            "attendance_id": c.attendance_id,
            "course_name": c_name,
            "date": c.date.isoformat(),
            "requested_status": c.requested_status,
            "reason": c.reason,
            "attachment_path": c.attachment_path,
            "status": c.status,
            "remarks": c.remarks,
            "created_at": c.created_at.isoformat()
        })
    return {"success": True, "data": results}

@router.post("/change-password")
def change_password(
    data: PasswordChangeRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Update student password securely."""
    if not verify_password(data.old_password, current_user.password_hash):
        raise HTTPException(status_code=400, detail="Incorrect old password")
        
    current_user.password_hash = get_password_hash(data.new_password)
    db.commit()
    
    log_activity(db, current_user.id, "Change Password", "Student changed password successfully")
    return {"success": True, "message": "Password changed successfully"}


# ─── STUDENT DASHBOARD AGGREGATION ─────────────────────────────
@router.get("/dashboard")
def student_dashboard_data(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    student = get_student_profile(current_user, db)
    today = date.today()

    # Today's schedule (timetable)
    weekday_name = today.strftime("%A")
    slots = db.query(Timetable, Course, SubjectAllocation).join(
        SubjectAllocation, Timetable.subject_allocation_id == SubjectAllocation.id
    ).join(
        Course, SubjectAllocation.subject_id == Course.id
    ).filter(
        SubjectAllocation.section_id == student.section_id,
        SubjectAllocation.is_deleted == 0,
        Timetable.day_of_week == weekday_name,
        Timetable.is_deleted == 0
    ).order_by(Timetable.start_time).all()

    today_schedule = []
    for t, c, sa in slots:
        today_schedule.append({
            "course_name": c.name,
            "course_code": c.code,
            "start_time": str(t.start_time)[:5] if t.start_time else "",
            "end_time": str(t.end_time)[:5] if t.end_time else "",
            "room": str(t.classroom_id) if t.classroom_id else "",
        })

    # Unread notifications
    unread_count = db.query(NotificationReceiver).filter(
        NotificationReceiver.receiver_id == current_user.id,
        NotificationReceiver.is_read == 0
    ).count()

    # Profile completion & face status
    face_count = db.query(StudentFaceEmbedding).filter(
        StudentFaceEmbedding.student_id == student.id,
        StudentFaceEmbedding.is_approved == 1
    ).count()

    pending_face = db.query(StudentFaceEmbedding).filter(
        StudentFaceEmbedding.student_id == student.id,
        StudentFaceEmbedding.is_approved == 0
    ).count()

    profile_fields = ["father_name", "gender", "phone", "address"]
    filled = sum(1 for f in profile_fields if getattr(student, f, None))
    profile_completion = round(filled / len(profile_fields) * 100)

    return {
        "success": True,
        "data": {
            "today_schedule": today_schedule,
            "unread_notifications": unread_count,
            "profile_completion": profile_completion,
            "face_registration": {
                "approved_embeddings": face_count,
                "pending_embeddings": pending_face,
                "status": student.registration_status,
            }
        }
    }


@router.get("/assignments")
def list_assignments(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """List assignments for the student's enrolled sections."""
    student = get_student_profile(current_user, db)

    assignments = db.query(Assignment, SubjectAllocation, Course).join(
        SubjectAllocation, Assignment.subject_allocation_id == SubjectAllocation.id
    ).join(
        Course, SubjectAllocation.subject_id == Course.id
    ).filter(
        SubjectAllocation.section_id == student.section_id,
        SubjectAllocation.is_deleted == 0,
        Assignment.is_deleted == 0,
        Assignment.status == "active"
    ).order_by(Assignment.created_at.desc()).all()

    results = []
    for a, sa, c in assignments:
        # Check if already submitted
        sub = db.query(AssignmentSubmission).filter(
            AssignmentSubmission.assignment_id == a.id,
            AssignmentSubmission.student_id == student.id,
            AssignmentSubmission.is_deleted == 0
        ).first()
        results.append({
            "id": a.id,
            "title": a.title,
            "description": a.description,
            "file_path": a.file_path,
            "due_date": a.due_date.isoformat() if a.due_date else None,
            "course_name": c.name,
            "course_code": c.code,
            "submitted": sub is not None,
            "submission_id": sub.id if sub else None,
            "submitted_at": sub.submitted_at.isoformat() if sub and sub.submitted_at else None,
            "created_at": a.created_at.isoformat() if a.created_at else None,
        })
    return {"success": True, "data": results}


@router.post("/submit-assignment")
def submit_assignment(
    data: AssignmentSubmissionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """Submit an assignment with file attachment."""
    student = get_student_profile(current_user, db)

    assignment = db.query(Assignment).filter(
        Assignment.id == data.assignment_id,
        Assignment.is_deleted == 0,
        Assignment.status == "active"
    ).first()
    if not assignment:
        raise HTTPException(status_code=404, detail="Assignment not found or closed")

    # Check duplicate
    existing = db.query(AssignmentSubmission).filter(
        AssignmentSubmission.assignment_id == data.assignment_id,
        AssignmentSubmission.student_id == student.id,
        AssignmentSubmission.is_deleted == 0
    ).first()
    if existing:
        raise HTTPException(status_code=400, detail="Already submitted this assignment")

    file_url = None
    if data.file_base64 and data.file_name:
        try:
            file_bytes = base64.b64decode(data.file_base64)
            filename = f"sub_{student.id}_{int(datetime.now().timestamp())}_{data.file_name}"
            save_path = os.path.join(settings.UPLOAD_DIR, "submissions", filename)
            with open(save_path, "wb") as f:
                f.write(file_bytes)
            file_url = f"/uploads/submissions/{filename}"
        except Exception as e:
            raise HTTPException(status_code=400, detail=f"File save failed: {str(e)}")

    new_sub = AssignmentSubmission(
        assignment_id=data.assignment_id,
        student_id=student.id,
        file_path=file_url or "",
        remarks=data.remarks,
        created_by=current_user.id
    )
    db.add(new_sub)
    db.commit()

    log_activity(db, current_user.id, "Submit Assignment",
                 f"Submitted assignment {data.assignment_id}")
    return {"success": True, "message": "Assignment submitted successfully"}


@router.get("/announcements")
def list_announcements(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["student"]))
):
    """List announcements for the student's enrolled sections."""
    student = get_student_profile(current_user, db)

    announcements = db.query(Notification, User.name.label("sender_name")).join(
        User, Notification.sender_id == User.id
    ).join(
        NotificationReceiver, NotificationReceiver.notification_id == Notification.id
    ).filter(
        NotificationReceiver.receiver_id == current_user.id,
        Notification.is_deleted == 0,
        Notification.notification_type.in_(["announcement", "exam", "holiday", "attendance_alert", "low_attendance"])
    ).order_by(Notification.created_at.desc()).all()

    results = []
    for n, sender_name in announcements:
        results.append({
            "id": n.id,
            "title": n.title,
            "message": n.message,
            "priority": n.priority,
            "notification_type": n.notification_type,
            "sender_name": sender_name,
            "created_at": n.created_at.isoformat() if n.created_at else None,
        })
    return {"success": True, "data": results}
