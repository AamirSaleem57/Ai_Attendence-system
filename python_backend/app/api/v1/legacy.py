from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from sqlalchemy import func
import base64
import os
import cv2
from pydantic import BaseModel

from ...core.database import get_db
from ...models.db_models import Student, StudentFaceEmbedding, User
from ...core.security import encrypt_embedding
from ...services.ai_engine import ai_face_engine

router = APIRouter(tags=["legacy"])

class LegacyRegisterFace(BaseModel):
    student_id: str
    image: str

class LegacyDeleteFace(BaseModel):
    student_id: str

@router.post("/register-face")
@router.post("//register-face")
def register_face(data: LegacyRegisterFace, db: Session = Depends(get_db)):
    """Legacy compatibility endpoint for admin face registration."""
    student = db.query(Student).filter(Student.student_code == data.student_id).first()
    if not student:
        raise HTTPException(status_code=404, detail=f"Student with code {data.student_id} not found")
        
    try:
        # Decode BGR
        img = ai_face_engine.decode_base64_image(data.image)
        # Detect
        det = ai_face_engine.detect_face(img)
        if not det:
            raise HTTPException(status_code=400, detail="No face detected in the image")
            
        aligned = ai_face_engine.align_face(img, det["landmarks"])
        # Extract ArcFace embedding
        emb = ai_face_engine.extract_embedding(aligned)
        
        # Get current face registration version (increments if student updates face)
        current_version = db.query(func.max(StudentFaceEmbedding.version)).filter(
            StudentFaceEmbedding.student_id == student.id
        ).scalar() or 0
        new_version = current_version + 1
        
        # Create and save embedding (auto-approved since uploaded by admin)
        db_emb = StudentFaceEmbedding(
            student_id=student.id,
            embedding=encrypt_embedding(emb),
            pose="front",
            version=new_version,
            is_approved=1
        )
        db.add(db_emb)
        
        # Save image file to known_faces for potential legacy checks
        from ...core.config import settings
        os.makedirs(settings.KNOWN_FACES_DIR, exist_ok=True)
        img_path = os.path.join(settings.KNOWN_FACES_DIR, f"{data.student_id}.jpg")
        try:
            cv2.imwrite(img_path, aligned)
            student.face_photo = f"known_faces/{data.student_id}.jpg"
        except Exception as e_file:
            print(f"[Legacy API] Failed to save face image file: {e_file}")
            
        # Update student registration status
        student.registration_status = "approved"
        
        # Activate User account
        user = db.query(User).filter(User.id == student.user_id).first()
        if user:
            user.is_active = 1
            
        db.commit()
        return {
            "success": True,
            "message": f"Face registered and approved for student {data.student_id}",
            "student_id": data.student_id
        }
    except HTTPException:
        raise
    except Exception as e:
        db.rollback()
        raise HTTPException(status_code=500, detail=f"Face registration failed: {str(e)}")

@router.post("/delete-face")
@router.post("//delete-face")
def delete_face(data: LegacyDeleteFace, db: Session = Depends(get_db)):
    """Legacy compatibility endpoint for admin face deletion."""
    student = db.query(Student).filter(Student.student_code == data.student_id).first()
    if not student:
        raise HTTPException(status_code=404, detail=f"Student with code {data.student_id} not found")
        
    try:
        # Delete all embeddings
        db.query(StudentFaceEmbedding).filter(
            StudentFaceEmbedding.student_id == student.id
        ).delete()
        
        # Delete image file if exists
        from ...core.config import settings
        img_path = os.path.join(settings.KNOWN_FACES_DIR, f"{data.student_id}.jpg")
        if os.path.exists(img_path):
            os.remove(img_path)
            
        student.face_photo = None
        student.registration_status = "pending_face"
        db.commit()
        return {
            "success": True,
            "message": f"Face deleted for student {data.student_id}"
        }
    except Exception as e:
        db.rollback()
        raise HTTPException(status_code=500, detail=f"Face deletion failed: {str(e)}")

# Add legacy health check support
@router.get("/health")
@router.get("//health")
def health_check():
    return {"status": "running", "message": "AI Backend Active"}
