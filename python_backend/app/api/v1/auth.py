from datetime import datetime, timedelta, timezone
import uuid
from fastapi import APIRouter, Depends, HTTPException, status, Request
from sqlalchemy.orm import Session
from typing import Optional, List

from ...core.database import get_db
from ...core.security import verify_password, get_password_hash, create_access_token, create_refresh_token, decode_token, sanitize_text, sanitize_dict
from ...models.db_models import User, Invitation, Admin, Teacher, Student, AuditLog, LoginHistory, ActiveSession, OtpVerification
from ...schemas.schemas import LoginRequest, Token, RefreshTokenRequest, InvitationVerify, StudentProfileComplete, TeacherProfileComplete, ForgotPasswordRequest, ResetPasswordRequest
from ...core.config import settings
from ...core.security_middleware import (
    limiter, get_client_ip,
    get_login_rate_key, get_forgot_password_rate_key,
    blacklist_token,
)

router = APIRouter(prefix="/auth", tags=["auth"])

def log_activity(db: Session, user_id: Optional[int], action: str, details: str):
    """Helper to write audit log entries."""
    log = AuditLog(
        user_id=user_id,
        action=action,
        details=details
    )
    db.add(log)
    db.commit()

class AuthenticateUser:
    def __init__(self, allowed_roles: list = []):
        self.allowed_roles = allowed_roles

    def __call__(self, request: Request, db: Session = Depends(get_db)) -> User:
        auth_header = request.headers.get("Authorization")
        if not auth_header:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Not authenticated",
                headers={"WWW-Authenticate": "Bearer"},
            )
        
        parts = auth_header.split()
        if len(parts) != 2 or parts[0].lower() != "bearer":
            raise HTTPException(status_code=401, detail="Invalid token header format")
            
        token = parts[1]
        try:
            payload = decode_token(token)
            user_id = payload.get("sub")
            token_type = payload.get("type")
            
            if token_type != "access":
                raise HTTPException(status_code=401, detail="Invalid token type")
                
            user = db.query(User).filter(User.id == user_id, User.is_active == 1, User.is_deleted == 0).first()
            if not user:
                raise HTTPException(status_code=401, detail="User not found or inactive")
                
            if self.allowed_roles and user.role not in self.allowed_roles:
                raise HTTPException(status_code=403, detail="Permission denied")
                
            # Verify active session exists in DB
            token_hash = str(uuid.uuid5(uuid.NAMESPACE_DNS, token))
            session_check = db.query(ActiveSession).filter(ActiveSession.token_hash == token_hash).first()
            if not session_check:
                raise HTTPException(status_code=401, detail="Session not found")
            expires = session_check.expires_at
            if expires.tzinfo is None:
                expires = expires.replace(tzinfo=timezone.utc)
            if expires < datetime.now(timezone.utc):
                raise HTTPException(status_code=401, detail="Session expired or invalid")
                
            return user
        except Exception as e:
            raise HTTPException(status_code=401, detail=f"Authentication failed: {str(e)}")

@router.post("/login", response_model=Token)
@limiter.limit(settings.RATE_LIMIT_LOGIN, key_func=get_login_rate_key)
def login(data: LoginRequest, request: Request, db: Session = Depends(get_db)):
    """Authenticate credentials, create JWT tokens, record history, and track session."""
    ip_addr = get_client_ip(request)
    user_agt = request.headers.get("User-Agent", "Unknown")

    user = db.query(User).filter(User.email == data.email, User.is_deleted == 0).first()
    if not user:
        # Log failure
        hist = LoginHistory(
            user_id=1, # Default system account target
            ip_address=ip_addr,
            user_agent=user_agt,
            status="failed",
            failure_reason="Incorrect email"
        )
        db.add(hist)
        db.commit()
        raise HTTPException(status_code=400, detail="Incorrect email or password")
        
    if user.role != data.role:
        hist = LoginHistory(
            user_id=user.id,
            ip_address=ip_addr,
            user_agent=user_agt,
            status="failed",
            failure_reason="Role mismatch"
        )
        db.add(hist)
        db.commit()
        raise HTTPException(status_code=400, detail="Invalid role specified for this account")
        
    if not verify_password(data.password, user.password_hash):
        hist = LoginHistory(
            user_id=user.id,
            ip_address=ip_addr,
            user_agent=user_agt,
            status="failed",
            failure_reason="Incorrect password"
        )
        db.add(hist)
        db.commit()
        raise HTTPException(status_code=400, detail="Incorrect email or password")
        
    if not user.is_active:
        raise HTTPException(status_code=400, detail="Account is pending approval or inactive")
        
    # Check registration status for student
    if user.role == "student":
        student = db.query(Student).filter(Student.user_id == user.id).first()
        if student and student.registration_status != "approved":
            raise HTTPException(
                status_code=400, 
                detail=f"Registration not approved. Status: {student.registration_status}"
            )
            
    # Generate tokens
    access_token = create_access_token(subject=user.id)
    refresh_token = create_refresh_token(subject=user.id)
    
    # Store Active Session
    token_hash = str(uuid.uuid5(uuid.NAMESPACE_DNS, access_token))
    session = ActiveSession(
        user_id=user.id,
        token_hash=token_hash,
        device_info=user_agt[:255],
        ip_address=ip_addr,
        expires_at=datetime.now(timezone.utc) + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    )
    db.add(session)
    
    # Record Login History
    hist = LoginHistory(
        user_id=user.id,
        ip_address=ip_addr,
        user_agent=user_agt,
        status="success"
    )
    db.add(hist)
    
    # Store refresh token in user model
    user.token = refresh_token
    db.commit()
    
    log_activity(db, user.id, "User Login", f"Logged in as {user.role} from IP {ip_addr}")
    
    user_data = {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "role": user.role,
        "phone": user.phone,
        "photo": user.photo
    }
    
    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer",
        "user": user_data
    }

@router.post("/logout")
def logout(request: Request, db: Session = Depends(get_db)):
    """Terminate the active session by deleting the token hash and blacklisting the JWT jti."""
    auth_header = request.headers.get("Authorization")
    if not auth_header:
        raise HTTPException(status_code=400, detail="Authorization header missing")
        
    parts = auth_header.split()
    if len(parts) == 2 and parts[0].lower() == "bearer":
        token = parts[1]
        token_hash = str(uuid.uuid5(uuid.NAMESPACE_DNS, token))

        # Blacklist jti
        try:
            payload = decode_token(token)
            jti = payload.get("jti")
            if jti:
                expires_at = datetime.fromtimestamp(payload["exp"], tz=timezone.utc)
                blacklist_token(jti, expires_at)
        except Exception:
            pass
        
        # Delete active session
        session = db.query(ActiveSession).filter(ActiveSession.token_hash == token_hash).first()
        if session:
            log_activity(db, session.user_id, "User Logout", "Logged out successfully")
            # Delete all sessions for this user (full logout)
            db.query(ActiveSession).filter(ActiveSession.user_id == session.user_id).delete()
            db.commit()
            return {"success": True, "message": "Session terminated successfully"}
            
    return {"success": False, "message": "No active session found"}

@router.post("/refresh")
def refresh_token(data: RefreshTokenRequest, request: Request, db: Session = Depends(get_db)):
    """Refresh expired access token using valid refresh token."""
    try:
        payload = decode_token(data.refresh_token)
        user_id = payload.get("sub")
        token_type = payload.get("type")
        
        if token_type != "refresh":
            raise HTTPException(status_code=400, detail="Invalid token type")
            
        user = db.query(User).filter(User.id == user_id, User.token == data.refresh_token, User.is_deleted == 0).first()
        if not user:
            raise HTTPException(status_code=401, detail="Invalid session or refresh token expired")
            
        access_token = create_access_token(subject=user.id)
        # Register new access session with real device info
        token_hash = str(uuid.uuid5(uuid.NAMESPACE_DNS, access_token))
        session = ActiveSession(
            user_id=user.id,
            token_hash=token_hash,
            device_info=request.headers.get("User-Agent", "Token Refresh")[:255],
            ip_address=get_client_ip(request),
            expires_at=datetime.now(timezone.utc) + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
        )
        db.add(session)
        db.commit()
        
        return {
            "access_token": access_token,
            "token_type": "bearer"
        }
    except Exception as e:
        raise HTTPException(status_code=401, detail=f"Token refresh failed: {str(e)}")

@router.post("/verify-invitation")
def verify_invitation(data: InvitationVerify, db: Session = Depends(get_db)):
    """Check if token or OTP invitation exists and is valid."""
    invite = db.query(Invitation).filter(Invitation.token == data.token, Invitation.is_deleted == 0).first()
    if not invite:
        raise HTTPException(status_code=400, detail="Invitation link is invalid")
        
    if invite.status != "pending":
        raise HTTPException(status_code=400, detail="Invitation has already been used or expired")
        
    if invite.expires_at.replace(tzinfo=timezone.utc) < datetime.now(timezone.utc):
        invite.status = "expired"
        db.commit()
        raise HTTPException(status_code=400, detail="Invitation has expired")
        
    if data.otp_code and invite.otp_code != data.otp_code:
        raise HTTPException(status_code=400, detail="Invalid OTP code")
        
    return {
        "success": True,
        "message": "Invitation is valid",
        "email_or_phone": invite.email_or_phone,
        "role": invite.role
    }

@router.post("/complete-student-registration")
@limiter.limit(settings.RATE_LIMIT_REGISTER, key_func=get_client_ip)
def complete_student_registration(data: StudentProfileComplete, request: Request, db: Session = Depends(get_db)):
    """Student fills registration using the invitation token and uploads data."""
    invite = db.query(Invitation).filter(Invitation.token == data.token, Invitation.is_deleted == 0).first()
    if not invite or invite.status != "pending":
        raise HTTPException(status_code=400, detail="Invitation invalid or expired")
        
    # Check email duplicate in users
    dup = db.query(User).filter(User.email == invite.email_or_phone, User.is_deleted == 0).first()
    if dup:
        raise HTTPException(status_code=400, detail="User already registered with this email")
        
    # XSS sanitize text fields
    safe_name = sanitize_text(data.name)
    safe_father = sanitize_text(data.father_name)
    safe_address = sanitize_text(data.address)
    safe_guardian = sanitize_text(data.guardian_name)
    safe_emergency = sanitize_text(data.emergency_contact)

    # 1. Create User
    new_user = User(
        role="student",
        name=safe_name or data.name,
        email=invite.email_or_phone,
        password_hash=get_password_hash(data.password),
        phone=data.phone,
        is_active=0 # Require admin approval
    )
    db.add(new_user)
    db.flush()
    
    # 2. Create Student Profile
    new_student = Student(
        user_id=new_user.id,
        student_code=data.student_code,
        roll_number=data.roll_number,
        father_name=safe_father or data.father_name,
        department_id=data.department_id,
        program_id=data.program_id,
        academic_year_id=data.academic_year_id,
        semester_id=data.semester_id,
        section_id=data.section_id,
        batch=data.batch,
        gender=data.gender,
        blood_group=data.blood_group,
        dob=data.dob,
        cnic=data.cnic,
        guardian_name=safe_guardian or data.guardian_name,
        guardian_phone=data.guardian_phone,
        emergency_contact=safe_emergency or data.emergency_contact,
        address=safe_address or data.address,
        registration_status="pending_face" # Step 6 / 7 face registration required
    )
    db.add(new_student)
    
    # Mark invitation registered
    invite.status = "registered"
    db.commit()
    
    log_activity(db, new_user.id, "Profile Completion", "Student completed profile registration")
    
    return {
        "success": True,
        "message": "Profile details saved. Proceed to register face dataset.",
        "student_id": new_student.id,
        "student_code": new_student.student_code
    }

@router.post("/complete-teacher-registration")
@limiter.limit(settings.RATE_LIMIT_REGISTER, key_func=get_client_ip)
def complete_teacher_registration(data: TeacherProfileComplete, request: Request, db: Session = Depends(get_db)):
    """Teacher completes registration using the invitation token."""
    invite = db.query(Invitation).filter(Invitation.token == data.token, Invitation.is_deleted == 0).first()
    if not invite or invite.status != "pending":
        raise HTTPException(status_code=400, detail="Invitation invalid or expired")
        
    # XSS sanitize
    safe_name = sanitize_text(data.name)
    safe_qual = sanitize_text(data.qualification)

    # Create User
    new_user = User(
        role="teacher",
        name=safe_name or data.name,
        email=invite.email_or_phone,
        password_hash=get_password_hash(data.password),
        phone=data.phone,
        is_active=0 # Requires admin approval
    )
    db.add(new_user)
    db.flush()
    
    # Create Teacher Profile
    new_teacher = Teacher(
        user_id=new_user.id,
        teacher_code=data.teacher_code,
        department_id=data.department_id,
        qualification=safe_qual or data.qualification,
        joining_date=data.joining_date
    )
    db.add(new_teacher)
    
    invite.status = "registered"
    db.commit()
    
    log_activity(db, new_user.id, "Profile Completion", "Teacher completed profile registration")
    
    return {
        "success": True,
        "message": "Profile details registered. Awaiting Admin Approval."
    }

@router.post("/forgot-password")
@limiter.limit(settings.RATE_LIMIT_FORGOT_PASSWORD, key_func=get_forgot_password_rate_key)
def forgot_password(data: ForgotPasswordRequest, request: Request, db: Session = Depends(get_db)):
    """Generate password reset OTP and save."""
    user = db.query(User).filter(User.email == data.email, User.is_deleted == 0).first()
    if not user:
        raise HTTPException(status_code=404, detail="Email not found")
        
    otp = str(uuid.uuid4().int)[:6] # Random 6 digit OTP
    
    # Save to OtpVerification table
    otp_verify = OtpVerification(
        user_id=user.id,
        email_or_phone=user.email,
        otp_code=otp,
        purpose="reset_password",
        expires_at=datetime.now(timezone.utc) + timedelta(minutes=15),
        is_verified=0
    )
    db.add(otp_verify)
    db.commit()
    
    log_activity(db, user.id, "Forgot Password Request", f"Password reset OTP generated: {otp}")
    
    return {
        "success": True,
        "message": "Reset code generated and dispatched.",
        "otp_code": otp
    }

@router.post("/reset-password")
def reset_password(data: ResetPasswordRequest, db: Session = Depends(get_db)):
    """Verify reset OTP and write new password."""
    user = db.query(User).filter(User.email == data.email, User.is_deleted == 0).first()
    if not user:
        raise HTTPException(status_code=404, detail="Email not found")
        
    otp_check = db.query(OtpVerification).filter(
        OtpVerification.user_id == user.id,
        OtpVerification.otp_code == data.otp_code,
        OtpVerification.purpose == "reset_password",
        OtpVerification.is_verified == 0
    ).order_by(OtpVerification.created_at.desc()).first()
    
    if not otp_check:
        raise HTTPException(status_code=400, detail="Invalid OTP code")
        
    if otp_check.expires_at.replace(tzinfo=timezone.utc) < datetime.now(timezone.utc):
        raise HTTPException(status_code=400, detail="OTP code has expired")
        
    user.password_hash = get_password_hash(data.new_password)
    otp_check.is_verified = 1
    db.commit()
    
    log_activity(db, user.id, "Password Reset", "Password reset successful via OTP verification")
    
    return {
        "success": True,
        "message": "Password reset successful. You can log in now."
    }

@router.post("/verify-otp")
def verify_otp(email_or_phone: str, otp_code: str, purpose: str, db: Session = Depends(get_db)):
    """Utility endpoint to verify generic phone/email registration OTPs."""
    otp_check = db.query(OtpVerification).filter(
        OtpVerification.email_or_phone == email_or_phone,
        OtpVerification.otp_code == otp_code,
        OtpVerification.purpose == purpose,
        OtpVerification.is_verified == 0
    ).order_by(OtpVerification.created_at.desc()).first()
    
    if not otp_check or otp_check.expires_at.replace(tzinfo=timezone.utc) < datetime.now(timezone.utc):
        return {"success": False, "message": "OTP is invalid or expired"}
        
    otp_check.is_verified = 1
    db.commit()
    return {"success": True, "message": "OTP verified successfully"}

# ─── Device / Session Management ──────────────────────────────

@router.get("/devices")
def list_devices(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser())
):
    """List all active sessions (devices) for the current user."""
    sessions = db.query(ActiveSession).filter(
        ActiveSession.user_id == current_user.id
    ).order_by(ActiveSession.created_at.desc()).all()

    return {
        "success": True,
        "devices": [
            {
                "id": s.id,
                "device_info": s.device_info,
                "ip_address": s.ip_address,
                "created_at": s.created_at.isoformat() if s.created_at else None,
                "expires_at": s.expires_at.isoformat() if s.expires_at else None,
                "is_current": False,  # Will be marked below
            }
            for s in sessions
        ],
        "total": len(sessions),
        "max_concurrent": settings.MAX_CONCURRENT_SESSIONS_PER_USER,
    }

@router.delete("/devices/{device_id}")
def revoke_device(
    device_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser())
):
    """Revoke/terminate a specific active session (device)."""
    session = db.query(ActiveSession).filter(
        ActiveSession.id == device_id,
        ActiveSession.user_id == current_user.id
    ).first()
    if not session:
        raise HTTPException(status_code=404, detail="Device session not found")

    db.delete(session)
    db.commit()

    log_activity(db, current_user.id, "Revoke Device", f"Revoked active session ID {device_id}")
    return {"success": True, "message": "Device session revoked"}
