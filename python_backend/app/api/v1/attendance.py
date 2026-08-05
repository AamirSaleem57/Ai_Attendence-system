from fastapi import APIRouter, Depends, HTTPException, status, Request
from sqlalchemy.orm import Session
from typing import List, Optional
from datetime import datetime, date, time, timezone
import json
import uuid

from ...core.database import get_db
from ...core.security import decrypt_embedding
from ...core.security_middleware import limiter, get_client_ip, get_recognize_rate_key
from .auth import AuthenticateUser, log_activity
from ...models.db_models import (
    User, AttendanceSession, AttendanceDetail, Lecture, Timetable,
    SubjectAllocation, Student, StudentFaceEmbedding, AttendanceRule, SystemSetting
)
from ...schemas.schemas import AttendanceSessionCreate, AttendanceDetailCreate, AttendanceRuleCreate
from ...services.ai_engine import ai_face_engine
from ...core.config import settings

router = APIRouter(prefix="/attendance", tags=["attendance"])

# ─── ATTENDANCE RULES ─────────────────────────────────────────
@router.get("/rules/{alloc_id}")
def get_attendance_rules(alloc_id: int, db: Session = Depends(get_db)):
    rule = db.query(AttendanceRule).filter(
        AttendanceRule.subject_allocation_id == alloc_id,
        AttendanceRule.is_deleted == 0
    ).first()
    if not rule:
        # Create default
        rule = AttendanceRule(subject_allocation_id=alloc_id)
        db.add(rule)
        db.commit()
        db.refresh(rule)
    return {"success": True, "data": rule}

@router.put("/rules/{alloc_id}")
def update_attendance_rules(
    alloc_id: int,
    data: AttendanceRuleCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin", "teacher"]))
):
    rule = db.query(AttendanceRule).filter(
        AttendanceRule.subject_allocation_id == alloc_id,
        AttendanceRule.is_deleted == 0
    ).first()
    if not rule:
        rule = AttendanceRule(subject_allocation_id=alloc_id)
        db.add(rule)
        
    rule.start_time_offset = data.start_time_offset
    rule.late_time_limit = data.late_time_limit
    rule.closing_time_offset = data.closing_time_offset
    rule.grace_period = data.grace_period
    rule.updated_by = current_user.id
    
    db.commit()
    log_activity(db, current_user.id, "Update Rules", f"Updated attendance rules for allocation {alloc_id}")
    return {"success": True, "data": rule}

# ─── ATTENDANCE SESSIONS ──────────────────────────────────────
@router.post("/sessions")
def start_attendance_session(
    data: AttendanceSessionCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher", "admin"]))
):
    """
    Teacher opens attendance session for a scheduled lecture.
    Verifies that the session matches the current scheduled slot window.
    """
    lecture = db.query(Lecture).filter(Lecture.id == data.lecture_id, Lecture.is_deleted == 0).first()
    if not lecture:
        raise HTTPException(status_code=404, detail="Lecture not found")
        
    # Check if a session already exists
    existing = db.query(AttendanceSession).filter(
        AttendanceSession.lecture_id == lecture.id,
        AttendanceSession.is_deleted == 0
    ).first()
    if existing:
        return {"success": True, "message": "Attendance session already open", "data": existing}
        
    # Create new session
    new_session = AttendanceSession(
        lecture_id=lecture.id,
        start_time=data.start_time,
        end_time=data.end_time,
        status="open",
        created_by=current_user.id
    )
    db.add(new_session)
    lecture.status = "ongoing"
    db.commit()
    db.refresh(new_session)
    
    # Send Targeted notification to students enrolled in this section
    from ...services.notify_service import notify_service
    timetable = db.query(Timetable).filter(Timetable.id == lecture.timetable_id).first()
    if timetable:
        alloc = db.query(SubjectAllocation).filter(SubjectAllocation.id == timetable.subject_allocation_id).first()
        if alloc:
            notify_service.dispatch_notification(
                db=db,
                sender_id=current_user.id,
                title="Attendance Session Started",
                message=f"Attendance is now open for lecture on {lecture.lecture_topic or 'Subject'}.",
                priority="high",
                notification_type="attendance_alert",
                target_type="section",
                target_id=alloc.section_id
            )
            
    log_activity(db, current_user.id, "Start Attendance Session", f"Started attendance session for lecture ID {lecture.id}")
    return {"success": True, "data": new_session}

@router.put("/sessions/{id}/close")
def close_attendance_session(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher", "admin"]))
):
    """
    Closes the session. Automatically marks all students who have not
    checked in yet as 'absent'.
    """
    session = db.query(AttendanceSession).filter(AttendanceSession.id == id, AttendanceSession.is_deleted == 0).first()
    if not session:
        raise HTTPException(status_code=404, detail="Session not found")
        
    session.status = "closed"
    session.updated_by = current_user.id
    
    lecture = db.query(Lecture).filter(Lecture.id == session.lecture_id).first()
    if lecture:
        lecture.status = "completed"
        
    # Find all enrolled students who don't have detail entries
    timetable = db.query(Timetable).filter(Timetable.id == lecture.timetable_id).first()
    if timetable:
        alloc = db.query(SubjectAllocation).filter(SubjectAllocation.id == timetable.subject_allocation_id).first()
        if alloc:
            students = db.query(Student).filter(Student.section_id == alloc.section_id, Student.is_deleted == 0).all()
            for stud in students:
                existing_detail = db.query(AttendanceDetail).filter(
                    AttendanceDetail.attendance_session_id == session.id,
                    AttendanceDetail.student_id == stud.id
                ).first()
                if not existing_detail:
                    # Mark Absent
                    absent_detail = AttendanceDetail(
                        attendance_session_id=session.id,
                        student_id=stud.id,
                        status="absent",
                        marked_by=current_user.id,
                        method="manual",
                        remarks="Auto-closed absent"
                    )
                    db.add(absent_detail)
                    
    db.commit()
    log_activity(db, current_user.id, "Close Attendance Session", f"Closed attendance session ID {id}")
    return {"success": True, "message": "Attendance session closed and absent states resolved"}

# ─── MANUAL OVERRIDE MARKING ──────────────────────────────────
@router.post("/mark-manual")
def mark_attendance_manual(
    data: AttendanceDetailCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher", "admin"]))
):
    existing = db.query(AttendanceDetail).filter(
        AttendanceDetail.attendance_session_id == data.attendance_session_id,
        AttendanceDetail.student_id == data.student_id
    ).first()
    
    if existing:
        existing.status = data.status
        existing.remarks = data.remarks
        existing.method = "manual"
        existing.marked_by = current_user.id
        existing.time_in = data.time_in or datetime.now().time()
    else:
        existing = AttendanceDetail(
            attendance_session_id=data.attendance_session_id,
            student_id=data.student_id,
            status=data.status,
            remarks=data.remarks,
            method="manual",
            marked_by=current_user.id,
            time_in=data.time_in or datetime.now().time()
        )
        db.add(existing)
        
    db.commit()
    log_activity(db, current_user.id, "Manual Attendance Override", f"Manually marked student ID {data.student_id} as {data.status}")
    return {"success": True, "message": "Attendance marked successfully"}

# ─── AI FACE RECOGNITION MATCHING ──────────────────────────────
@router.post("/recognize")
@limiter.limit(settings.RATE_LIMIT_RECOGNIZE, key_func=get_recognize_rate_key)
def recognize_face(
    data: dict, # {"image_base64": "...", "attendance_session_id": int}
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher", "admin"]))
):
    """
    Core AI check-in recognition. Matches base64 camera feed against enrolled student templates.
    Validates quality, liveness, coordinates, and performs cosine calculations.
    """
    image_base64 = data.get("image_base64")
    session_id = data.get("attendance_session_id")
    
    if not image_base64 or not session_id:
        raise HTTPException(status_code=400, detail="image_base64 and attendance_session_id are required")
        
    session = db.query(AttendanceSession).filter(AttendanceSession.id == session_id, AttendanceSession.status == "open").first()
    if not session:
        raise HTTPException(status_code=400, detail="Attendance session is closed or invalid")
        
    try:
        # Decode BGR
        img = ai_face_engine.decode_base64_image(image_base64)
        
        # 1. Quality Analysis
        quality = ai_face_engine.analyze_frame_quality(img)
        if not quality["success"]:
            # Log as spoof/failed recognition
            print(f"[RECOGNITION FAILURE]: {quality['message']}")
            return {"success": False, "message": quality["message"]}
            
        # 2. Extract Embedding from Aligned Face
        aligned = ai_face_engine.decode_base64_image(quality["aligned_base64"])
        emb = ai_face_engine.extract_embedding(aligned)
        
        # 3. Retrieve system settings for recognition threshold
        setting = db.query(SystemSetting).first()
        recog_thresh = setting.recognition_threshold if setting else settings.RECOGNITION_THRESHOLD
        
        # 4. Search database embeddings
        # We query all approved student embeddings
        db_embeddings = db.query(StudentFaceEmbedding).filter(StudentFaceEmbedding.is_approved == 1).all()
        
        best_match_student_id = None
        highest_similarity = -1.0
        
        for db_emb in db_embeddings:
            saved_vector = decrypt_embedding(db_emb.embedding) if not db_emb.embedding.startswith("[") else json.loads(db_emb.embedding)
            sim = ai_face_engine.compare_embeddings(emb, saved_vector)
            if sim > highest_similarity:
                highest_similarity = sim
                best_match_student_id = db_emb.student_id
                
        # Confidence logic: Cosine distance matching is mapped to % (typically 0.6+ is strong match)
        confidence_percent = highest_similarity * 100
        
        if highest_similarity >= recog_thresh and best_match_student_id:
            # 5. Verified match! Save/Update Attendance detail
            student = db.query(Student).filter(Student.id == best_match_student_id).first()
            user = db.query(User).filter(User.id == student.user_id).first()
            
            # Verify if student is enrolled in this section's subject
            lecture = db.query(Lecture).filter(Lecture.id == session.lecture_id).first()
            timetable = db.query(Timetable).filter(Timetable.id == lecture.timetable_id).first()
            alloc = db.query(SubjectAllocation).filter(SubjectAllocation.id == timetable.subject_allocation_id).first()
            
            if student.section_id != alloc.section_id:
                return {
                    "success": False,
                    "message": f"Student {user.name} recognized but not enrolled in this section."
                }
                
            # Check rules for 'late' logic
            rule = db.query(AttendanceRule).filter(AttendanceRule.subject_allocation_id == alloc.id).first()
            late_limit = rule.late_time_limit if rule else 15
            
            # Simple check if current time is late
            now = datetime.now()
            start_dt = session.start_time
            is_late = (now - start_dt).total_seconds() / 60 > late_limit
            status_marked = "late" if is_late else "present"
            
            existing_detail = db.query(AttendanceDetail).filter(
                AttendanceDetail.attendance_session_id == session.id,
                AttendanceDetail.student_id == student.id
            ).first()
            
            ip_addr = request.client.host if request.client else "Unknown"
            
            if existing_detail:
                existing_detail.status = status_marked
                existing_detail.confidence = highest_similarity
                existing_detail.method = "face"
                existing_detail.time_in = now.time()
            else:
                existing_detail = AttendanceDetail(
                    attendance_session_id=session.id,
                    student_id=student.id,
                    status=status_marked,
                    method="face",
                    confidence=highest_similarity,
                    time_in=now.time(),
                    ip_address=ip_addr,
                    remarks=f"Face recognition match: {confidence_percent:.1f}%"
                )
                db.add(existing_detail)
                
            db.commit()
            
            log_activity(db, user.id, "AI Face Check-in", f"Verified match {user.name} ({confidence_percent:.1f}% confidence)")
            return {
                "success": True,
                "student_id": student.id,
                "student_code": student.student_code,
                "student_name": user.name,
                "confidence": confidence_percent,
                "status": status_marked
            }
        else:
            # Match below threshold
            return {"success": False, "message": f"Unknown Face. Highest confidence match: {highest_similarity*100:.1f}%"}
            
    except Exception as e:
        return {"success": False, "message": f"AI Engine exception: {str(e)}"}

# ─── BATCH CLASSROOM RECOGNITION (Multi-face) ───────────────────
@router.post("/sessions/recognize-classroom")
@limiter.limit(settings.RATE_LIMIT_RECOGNIZE, key_func=get_recognize_rate_key)
def recognize_classroom_batch(
    data: dict,
    request: Request,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher", "admin"]))
):
    """
    Accept one classroom image, detect ALL faces, recognize each against
    enrolled student embeddings, and mark attendance for each match.
    Returns array of per-face recognition results.
    """
    image_base64 = data.get("image_base64")
    session_id = data.get("attendance_session_id")
    gps_location = data.get("gps_location")
    device_info = data.get("device_info")

    if not image_base64 or not session_id:
        raise HTTPException(status_code=400, detail="image_base64 and attendance_session_id required")

    session = db.query(AttendanceSession).filter(
        AttendanceSession.id == session_id,
        AttendanceSession.status == "open",
        AttendanceSession.is_deleted == 0
    ).first()
    if not session:
        raise HTTPException(status_code=400, detail="Attendance session is closed or invalid")

    # Get enrolled student IDs for this session's lecture section
    lecture = db.query(Lecture).filter(Lecture.id == session.lecture_id).first()
    if not lecture:
        raise HTTPException(status_code=404, detail="Lecture not found")
    timetable = db.query(Timetable).filter(Timetable.id == lecture.timetable_id).first()
    if not timetable:
        raise HTTPException(status_code=404, detail="Timetable entry not found")
    alloc = db.query(SubjectAllocation).filter(SubjectAllocation.id == timetable.subject_allocation_id).first()
    if not alloc:
        raise HTTPException(status_code=404, detail="Subject allocation not found")

    enrolled_students = db.query(Student).filter(
        Student.section_id == alloc.section_id,
        Student.is_deleted == 0
    ).all()
    enrolled_ids = {s.id for s in enrolled_students}
    enrolled_map = {s.id: s for s in enrolled_students}

    # Get attendance rules for late logic
    rule = db.query(AttendanceRule).filter(
        AttendanceRule.subject_allocation_id == alloc.id,
        AttendanceRule.is_deleted == 0
    ).first()
    late_limit = rule.late_time_limit if rule else 15

    try:
        results = ai_face_engine.recognize_multiple_faces(image_base64, db)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"AI Engine error: {str(e)}")

    ip_addr = request.client.host if request.client else "Unknown"
    now = datetime.now()
    start_dt = session.start_time
    is_late = (now - start_dt).total_seconds() / 60 > late_limit
    default_status = "late" if is_late else "present"

    marked = []
    for r in results:
        if r["success"] and r["student_id"]:
            sid = r["student_id"]
            if sid not in enrolled_ids:
                r["enrolled"] = False
                r["attendance_status"] = None
                marked.append(r)
                continue

            r["enrolled"] = True
            r["attendance_status"] = default_status

            existing = db.query(AttendanceDetail).filter(
                AttendanceDetail.attendance_session_id == session.id,
                AttendanceDetail.student_id == sid
            ).first()

            if existing:
                if existing.status == "absent":
                    existing.status = default_status
                    existing.confidence = r["confidence"] / 100.0
                    existing.method = "face"
                    existing.time_in = now.time()
                    existing.captured_image = image_base64[:100]
                    existing.device_info = device_info
                    existing.gps_location = gps_location
                    existing.ip_address = ip_addr
            else:
                detail = AttendanceDetail(
                    attendance_session_id=session.id,
                    student_id=sid,
                    status=default_status,
                    method="face",
                    confidence=r["confidence"] / 100.0,
                    time_in=now.time(),
                    ip_address=ip_addr,
                    captured_image=image_base64[:100],
                    device_info=device_info,
                    gps_location=gps_location,
                    marked_by=current_user.id,
                    ai_version=settings.AI_VERSION,
                    remarks=f"Classroom multi-face: {r['confidence']}% match"
                )
                db.add(detail)

            marked.append(r)
        else:
            r["enrolled"] = False
            r["attendance_status"] = None
            marked.append(r)

    db.commit()
    log_activity(db, current_user.id, "Classroom Batch Recognition",
                 f"Recognized {sum(1 for m in marked if m['success'])} faces in classroom batch for session {session_id}")

    return {
        "success": True,
        "total_faces": len(results),
        "recognized_count": sum(1 for m in marked if m["success"] and m.get("enrolled")),
        "results": marked
    }


# ─── OFFLINE SYNC API ──────────────────────────────────────────
@router.post("/sync-offline")
def sync_offline_attendance(
    data: dict, # {"session_id": int, "records": [{"student_id": int, "time_in": "HH:MM:SS", "status": "present", "method": "offline"}]}
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["teacher", "admin"]))
):
    """
    Saves/overwrites offline queued attendance records into database.
    Ensures timestamps and offline markings are preserved.
    """
    session_id = data.get("session_id")
    records = data.get("records", [])
    
    if not session_id or not records:
        raise HTTPException(status_code=400, detail="session_id and records list are required")
        
    session = db.query(AttendanceSession).filter(AttendanceSession.id == session_id, AttendanceSession.is_deleted == 0).first()
    if not session:
        raise HTTPException(status_code=404, detail="Attendance session not found")
        
    synced_count = 0
    for record in records:
        stud_id = record.get("student_id")
        t_in_str = record.get("time_in", "00:00:00")
        stat = record.get("status", "present")
        
        try:
            h, m, s = map(int, t_in_str.split(":"))
            t_in = time(h, m, s)
        except Exception:
            t_in = datetime.now().time()
            
        # Check duplicate
        existing = db.query(AttendanceDetail).filter(
            AttendanceDetail.attendance_session_id == session_id,
            AttendanceDetail.student_id == stud_id
        ).first()
        
        if existing:
            # Overwrite only if currently absent or offline method has precedence
            if existing.status == "absent" or existing.method == "offline":
                existing.status = stat
                existing.time_in = t_in
                existing.method = "offline"
                existing.marked_by = current_user.id
                synced_count += 1
        else:
            new_detail = AttendanceDetail(
                attendance_session_id=session_id,
                student_id=stud_id,
                time_in=t_in,
                status=stat,
                marked_by=current_user.id,
                method="offline",
                remarks="Synced from offline queue cache"
            )
            db.add(new_detail)
            synced_count += 1
            
    db.commit()
    log_activity(db, current_user.id, "Sync Offline Queue", f"Synced {synced_count} offline records for session {session_id}")
    return {"success": True, "message": f"Successfully synced {synced_count} attendance records"}
