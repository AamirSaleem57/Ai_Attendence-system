from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session, joinedload
from typing import Optional

from ...core.database import get_db
from ...core.security import sanitize_text
from .auth import AuthenticateUser
from ...models.db_models import User, Notification, NotificationReceiver
from ...schemas.schemas import NotificationCreate, HolidayCreate, ExamScheduleCreate
from ...services.notify_service import notify_service
from ...core.config import settings

router = APIRouter(prefix="/notifications", tags=["notifications"])

@router.get("")
def get_notifications(
    unread_only: bool = False,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser())
):
    """Retrieve notifications for the current user via NotificationReceiver."""
    query = db.query(Notification).join(
        NotificationReceiver,
        NotificationReceiver.notification_id == Notification.id
    ).filter(
        NotificationReceiver.receiver_id == current_user.id,
        Notification.is_deleted == 0
    )
    if unread_only:
        query = query.filter(NotificationReceiver.is_read == 0)

    results = query.order_by(Notification.created_at.desc()).all()
    out = []
    for n in results:
        out.append({
            "id": n.id,
            "sender_id": n.sender_id,
            "title": n.title,
            "message": n.message,
            "priority": n.priority,
            "notification_type": n.notification_type,
            "target_type": n.target_type,
            "target_id": n.target_id,
            "created_at": n.created_at.isoformat() if n.created_at else None,
        })
    return {"success": True, "data": out}

@router.post("")
def send_notification(
    data: NotificationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin", "teacher"]))
):
    """Broadcast notification via NotificationService."""
    # XSS sanitize
    safe_title = sanitize_text(data.title)
    safe_message = sanitize_text(data.message)
    notif_id = notify_service.dispatch_notification(
        db=db,
        sender_id=current_user.id,
        title=safe_title or data.title,
        message=safe_message or data.message,
        priority=data.priority or "medium",
        notification_type=data.notification_type,
        target_type=data.target_type,
        target_id=data.target_id
    )
    return {"success": True, "message": "Notification sent", "notification_id": notif_id}

@router.post("/create")
def create_notification(
    data: NotificationCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin", "teacher"]))
):
    """Alias for POST /notifications — unified dispatch."""
    return send_notification(data, db, current_user)

@router.post("/holiday")
def create_holiday(
    data: HolidayCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser(["admin", "super_admin"]))
):
    """Create a holiday and notify all users."""
    from ...models.db_models import Holiday
    new_h = Holiday(
        name=data.name,
        holiday_type=data.holiday_type or "public",
        start_date=data.start_date,
        end_date=data.end_date,
        created_by=current_user.id
    )
    db.add(new_h)
    db.flush()

    notify_service.dispatch_notification(
        db=db,
        sender_id=current_user.id,
        title=f"Holiday: {data.name}",
        message=f"Holiday from {data.start_date} to {data.end_date}",
        priority="medium",
        notification_type="holiday",
        target_type="university",
        target_id=None
    )
    db.commit()
    return {"success": True, "message": "Holiday created and notification sent"}

@router.put("/read-all")
def mark_all_read(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser())
):
    """Mark all notifications as read for this user."""
    db.query(NotificationReceiver).filter(
        NotificationReceiver.receiver_id == current_user.id,
        NotificationReceiver.is_read == 0
    ).update({"is_read": 1}, synchronize_session=False)
    db.commit()
    return {"success": True, "message": "All notifications marked read"}

@router.put("/{id}/read")
def mark_read(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser())
):
    """Mark a specific notification as read."""
    nr = db.query(NotificationReceiver).filter(
        NotificationReceiver.notification_id == id,
        NotificationReceiver.receiver_id == current_user.id
    ).first()
    if not nr:
        raise HTTPException(status_code=404, detail="Notification not found for this user")
    nr.is_read = 1
    db.commit()
    return {"success": True, "message": "Notification marked read"}

@router.get("/unread-count")
def unread_count(
    db: Session = Depends(get_db),
    current_user: User = Depends(AuthenticateUser())
):
    """Return the count of unread notifications for the current user."""
    count = db.query(NotificationReceiver).filter(
        NotificationReceiver.receiver_id == current_user.id,
        NotificationReceiver.is_read == 0
    ).count()
    return {"success": True, "count": count}
