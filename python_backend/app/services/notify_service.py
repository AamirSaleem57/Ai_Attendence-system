from typing import Optional, List
from sqlalchemy.orm import Session
from sqlalchemy import text

from ..models.db_models import Notification, NotificationReceiver, User, Student, Teacher, SubjectAllocation

class NotificationService:
    """
    UMS Multi-channel notification delivery service. Resolves targeting parameters
    and dispatches targeted in-app alerts and external placeholders.
    """
    @staticmethod
    def dispatch_notification(
        db: Session,
        sender_id: int,
        title: str,
        message: str,
        priority: str, # 'low', 'medium', 'high'
        notification_type: str, # 'attendance_alert', etc.
        target_type: str, # 'university', 'department', 'program', 'semester', 'section', 'specific_user'
        target_id: Optional[int] = None
    ) -> int:
        # 1. Create main notification template
        new_notification = Notification(
            sender_id=sender_id,
            title=title,
            message=message,
            priority=priority,
            notification_type=notification_type,
            target_type=target_type,
            target_id=target_id,
            created_by=sender_id
        )
        db.add(new_notification)
        db.flush() # Populate ID without committing
        
        # 2. Resolve target receiver user IDs
        receiver_ids = set()
        
        if target_type == "university":
            # All active, non-deleted teachers and students
            users = db.query(User).filter(User.role.in_(["teacher", "student"]), User.is_deleted == 0).all()
            receiver_ids.update([u.id for u in users])
            
        elif target_type == "department":
            # Teachers and Students in the department
            students = db.query(Student).filter(Student.department_id == target_id, Student.is_deleted == 0).all()
            teachers = db.query(Teacher).filter(Teacher.department_id == target_id, Teacher.is_deleted == 0).all()
            receiver_ids.update([s.user_id for s in students])
            receiver_ids.update([t.user_id for t in teachers])
            
        elif target_type == "program":
            # Students in the program
            students = db.query(Student).filter(Student.program_id == target_id, Student.is_deleted == 0).all()
            receiver_ids.update([s.user_id for s in students])
            
        elif target_type == "semester":
            # Students in this semester
            students = db.query(Student).filter(Student.semester_id == target_id, Student.is_deleted == 0).all()
            receiver_ids.update([s.user_id for s in students])
            
        elif target_type == "section":
            # Students in the section
            students = db.query(Student).filter(Student.section_id == target_id, Student.is_deleted == 0).all()
            receiver_ids.update([s.user_id for s in students])
            
            # Teachers allocated to this section
            allocs = db.query(SubjectAllocation).filter(SubjectAllocation.section_id == target_id, SubjectAllocation.is_deleted == 0).all()
            for alloc in allocs:
                teacher = db.query(Teacher).filter(Teacher.id == alloc.teacher_id).first()
                if teacher:
                    receiver_ids.add(teacher.user_id)
                    
        elif target_type == "specific_user":
            if target_id:
                receiver_ids.add(target_id)
                
        # 3. Create NotificationReceiver entries (in-app alerts)
        for r_id in receiver_ids:
            # Skip sending to self if sender
            if r_id == sender_id:
                continue
            recv = NotificationReceiver(
                notification_id=new_notification.id,
                receiver_id=r_id,
                is_read=0
            )
            db.add(recv)
            
            # 4. Multi-channel dispatches (External simulations)
            target_user = db.query(User).filter(User.id == r_id).first()
            if target_user:
                NotificationService._dispatch_external_channels(target_user, title, message, priority)
                
        db.commit()
        return new_notification.id

    @staticmethod
    def _dispatch_external_channels(user: User, title: str, message: str, priority: str):
        """Simulates SMS, Email, and Push notifications."""
        # Print logs representing successful API integrations (Twilio, Sendgrid, Firebase)
        print(f"[PUSH NOTIFICATION] Sent to user {user.email} (Priority: {priority}): {title}")
        if user.email:
            print(f"[EMAIL DISPATCH] Sent to {user.email}: {title} - {message[:50]}...")
        if user.phone:
            print(f"[SMS DISPATCH] Sent to {user.phone}: {title}")

# Singleton
notify_service = NotificationService()
