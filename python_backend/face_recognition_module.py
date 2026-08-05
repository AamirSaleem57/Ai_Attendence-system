import os
import base64
import uuid
import numpy as np
from PIL import Image
import io
import traceback

# DeepFace imports – wrapped so missing deps don't crash on import
try:
    from deepface import DeepFace
    from deepface.detectors import FaceDetector
    DEEPFACE_AVAILABLE = True
except Exception as e:
    DEEPFACE_AVAILABLE = False
    _import_error = str(e)

KNOWN_FACES_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "known_faces")
os.makedirs(KNOWN_FACES_DIR, exist_ok=True)

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------

def _decode_base64_image(base64_str: str) -> Image.Image:
    """Decode a base64 string (with or without data URI prefix) into a PIL Image."""
    if "," in base64_str:
        base64_str = base64_str.split(",")[1]
    missing_padding = len(base64_str) % 4
    if missing_padding:
        base64_str += "=" * (4 - missing_padding)
    image_bytes = base64.b64decode(base64_str)
    return Image.open(io.BytesIO(image_bytes)).convert("RGB")


def _get_student_image_path(student_id) -> str:
    return os.path.join(KNOWN_FACES_DIR, f"{student_id}.jpg")


# ---------------------------------------------------------------------------
# public API
# ---------------------------------------------------------------------------

def register_face(student_id, image_base64: str) -> dict:
    """
    Save a base64-encoded face image to known_faces/<student_id>.jpg.
    Returns {'success': True, 'message': '...', 'student_id': '...'}.
    """
    try:
        img = _decode_base64_image(image_base64)
        # Resize to a consistent size for storage
        img = img.resize((640, 640))
        save_path = _get_student_image_path(student_id)
        img.save(save_path, "JPEG", quality=85)
        return {
            "success": True,
            "message": f"Face registered for student {student_id}",
            "student_id": student_id,
        }
    except Exception as e:
        return {
            "success": False,
            "message": f"register_face failed: {str(e)}",
        }


def recognize_face(image_base64: str) -> dict:
    """
    Match a base64-encoded face against all images in known_faces/.

    Uses DeepFace.find() under the hood.  Returns the best match or
    {'student_id': None, 'status': 'unknown'}.

    Note: on first call DeepFace downloads the model weights (VGG-Face by
    default).  Subsequent calls are fast.
    """
    if not DEEPFACE_AVAILABLE:
        return {
            "success": False,
            "message": f"DeepFace not available – {_import_error}",
            "student_id": None,
            "status": "error",
        }

    known_files = [
        os.path.join(KNOWN_FACES_DIR, f)
        for f in os.listdir(KNOWN_FACES_DIR)
        if f.lower().endswith((".jpg", ".jpeg", ".png"))
    ]

    if not known_files:
        return {
            "success": False,
            "message": "No registered faces in database",
            "student_id": None,
            "status": "no_data",
        }

    # Decode the probe image and save temporarily (DeepFace.find() works on
    # file paths)
    try:
        img = _decode_base64_image(image_base64)
        probe_path = os.path.join(os.path.dirname(KNOWN_FACES_DIR), f"_probe_{uuid.uuid4().hex}.jpg")
        img.save(probe_path, "JPEG", quality=85)
    except Exception as e:
        return {
            "success": False,
            "message": f"Image decode failed: {str(e)}",
            "student_id": None,
            "status": "error",
        }

    try:
        # DeepFace.find() compares probe against the known_faces directory
        result_df = DeepFace.find(
            img_path=probe_path,
            db_path=KNOWN_FACES_DIR,
            enforce_detection=False,
            silent=True,
        )

        # Cleanup probe image
        if os.path.exists(probe_path):
            os.remove(probe_path)

        # DeepFace.find() returns a list of DataFrames (one per model backend).
        # We only use the default (first) backend.
        df = result_df[0] if isinstance(result_df, list) and len(result_df) > 0 else None

        if df is not None and not df.empty:
            # Sort by distance (lowest = best match) and take the first
            sorted_df = df.sort_values(by="distance")
            best = sorted_df.iloc[0]

            # Extract student_id from the filename (e.g. "known_faces/STU001.jpg")
            best_path = best.get("identity", "")
            student_id = os.path.splitext(os.path.basename(best_path))[0]

            # VGG-Face distance threshold: ~0.40 is a good cutoff
            distance = float(best.get("distance", 1.0))
            confidence = max(0, min(100, (1.0 - distance) * 100))

            if distance < 0.50:
                return {
                    "success": True,
                    "student_id": student_id,
                    "confidence": round(confidence, 2),
                    "distance": round(distance, 4),
                    "status": "recognized",
                }

        return {
            "success": True,
            "student_id": None,
            "status": "unknown",
            "message": "No matching face found",
        }

    except Exception as e:
        traceback.print_exc()
        if os.path.exists(probe_path):
            os.remove(probe_path)
        return {
            "success": False,
            "message": f"Face recognition error: {str(e)}",
            "student_id": None,
            "status": "error",
        }


def delete_face(student_id: str) -> dict:
    """Remove the stored face image for a student."""
    path = _get_student_image_path(student_id)
    if os.path.exists(path):
        os.remove(path)
        return {"success": True, "message": f"Face deleted for student {student_id}"}
    return {"success": False, "message": f"No face found for student {student_id}"}
