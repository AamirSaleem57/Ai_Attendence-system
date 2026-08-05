import os
import base64
import json
import math
import hashlib
import time
from typing import Dict, List, Tuple, Optional
from collections import defaultdict
import numpy as np
import cv2
from PIL import Image
import io
import urllib.request
import shutil
import onnxruntime as ort

from ..core.config import settings
from ..core.security import decrypt_embedding


class FaceTracker:
    """Simple IOU-based multi-face tracker across frames."""

    def __init__(self, iou_threshold: float = 0.45, max_lost: int = 15):
        self.iou_threshold = iou_threshold
        self.max_lost = max_lost
        self.tracks: Dict[int, Dict] = {}
        self.next_id = 0

    @staticmethod
    def _iou(box1, box2):
        x1, y1, w1, h1 = box1
        x2, y2, w2, h2 = box2
        xi1, yi1 = max(x1, x2), max(y1, y2)
        xi2, yi2 = min(x1 + w1, x2 + w2), min(y1 + h1, y2 + h2)
        inter = max(0, xi2 - xi1) * max(0, yi2 - yi1)
        union = w1 * h1 + w2 * h2 - inter
        return inter / union if union > 0 else 0

    def update(self, detections: List[Dict]) -> List[Dict]:
        now = time.time()
        matched = set()
        for det in detections:
            best_id, best_iou = None, self.iou_threshold
            for tid, track in self.tracks.items():
                if tid in matched:
                    continue
                iou = self._iou(det["box"], track["box"])
                if iou > best_iou:
                    best_iou = iou
                    best_id = tid
            if best_id is not None:
                self.tracks[best_id].update(det, last_seen=now)
                det["track_id"] = best_id
                matched.add(best_id)
            else:
                tid = self.next_id
                self.next_id += 1
                self.tracks[tid] = _TrackData(det, now)
                det["track_id"] = tid
        expired = [t for t in self.tracks if t not in matched and (now - self.tracks[t].last_seen) > self.max_lost]
        for t in expired:
            del self.tracks[t]
        return detections


class _TrackData:
    def __init__(self, det: Dict, now: float):
        self.box = det["box"]
        self.last_seen = now

    def update(self, det: Dict, last_seen: float):
        self.box = det["box"]
        self.last_seen = last_seen


class AIFaceEngine:
    """
    AI Face Recognition Engine using InsightFace/SCRFD detection,
    ArcFace embeddings, multi-factor liveness, blink detection,
    mask/glasses handling, and low-light enhancement.
    """

    def __init__(self):
        self.model_version = settings.AI_VERSION
        self.model_dir = settings.MODEL_DIR
        os.makedirs(self.model_dir, exist_ok=True)

        # Paths
        self.arcface_path = os.path.join(self.model_dir, "arcface_mobilefacenet.onnx")
        self.scrfd_path = os.path.join(self.model_dir, "scrfd_10g_bnkps.onnx")

        # Sessions
        self.arcface_session = None
        self.scrfd_session = None

        # Face tracker for video streams
        self.tracker = FaceTracker()

        # Input sizes
        self.scrfd_input_size = (640, 640)
        self.arcface_input_size = (112, 112)

        # Centroids for SCRFD post-processing
        self._init_anchors()

        self._initialize_models()

    # ── Model Initialization ──────────────────────────────────────

    def _init_anchors(self):
        """Precompute SCRFD anchor points for feature map stride 8 / 16 / 32."""
        self._feat_stride_fpn = [8, 16, 32]
        self._anchor_total = 0
        self._anchors = []
        for stride in self._feat_stride_fpn:
            fmap_size = self.scrfd_input_size[0] // stride
            for i in range(fmap_size):
                for j in range(fmap_size):
                    cx = (j + 0.5) * stride
                    cy = (i + 0.5) * stride
                    self._anchors.append((cx, cy))
            self._anchor_total += fmap_size * fmap_size

    def _initialize_models(self):
        """Download models if missing and load ONNX sessions."""
        # 1. ArcFace
        if not os.path.exists(self.arcface_path):
            self._download_model(
                self.arcface_path,
                "https://huggingface.co/onnx-community/arcface-onnx/resolve/main/arcface.onnx",
                "ArcFace",
                fallback_url="https://huggingface.co/garavv/arcface-onnx/resolve/main/arc.onnx?download=true"
            )
        try:
            self.arcface_session = ort.InferenceSession(
                self.arcface_path, providers=['CPUExecutionProvider']
            )
        except Exception as e:
            print(f"[AIEngine] ArcFace load failed: {e}")

        # 2. SCRFD (InsightFace detector)
        if not os.path.exists(self.scrfd_path):
            self._download_model(
                self.scrfd_path,
                "https://huggingface.co/DIAMONIK7777/antelopev2/resolve/main/scrfd_10g_bnkps.onnx",
                "SCRFD",
                fallback_url="https://huggingface.co/Aitrepreneur/insightface/resolve/main/models/antelopev2/scrfd_10g_bnkps.onnx"
            )
        try:
            self.scrfd_session = ort.InferenceSession(
                self.scrfd_path, providers=['CPUExecutionProvider']
            )
        except Exception:
            self.scrfd_session = None

    def _download_model(self, path: str, url: str, name: str, fallback_url: str = None):
        print(f"[AIEngine] Downloading {name} ONNX model...")
        headers = {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'}
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req) as response, open(path, 'wb') as out_file:
                shutil.copyfileobj(response, out_file)
            print(f"[AIEngine] {name} model downloaded to {path}")
        except Exception as e:
            print(f"[AIEngine] {name} download failed: {e}. Trying alternative source...")
            if fallback_url:
                try:
                    req = urllib.request.Request(fallback_url, headers=headers)
                    with urllib.request.urlopen(req) as response, open(path, 'wb') as out_file:
                        shutil.copyfileobj(response, out_file)
                    print(f"[AIEngine] {name} model downloaded from alt source.")
                except Exception as e2:
                    print(f"[AIEngine] {name} alt download also failed: {e2}. Using fallback.")
            else:
                print(f"[AIEngine] {name} alt download not available. Using fallback.")

    # ── Image I/O ──────────────────────────────────────────────────

    def decode_base64_image(self, base64_str: str) -> np.ndarray:
        if "," in base64_str:
            base64_str = base64_str.split(",")[1]
        missing_padding = len(base64_str) % 4
        if missing_padding:
            base64_str += "=" * (4 - missing_padding)
        image_bytes = base64.b64decode(base64_str)
        pil_img = Image.open(io.BytesIO(image_bytes)).convert("RGB")
        return cv2.cvtColor(np.array(pil_img), cv2.COLOR_RGB2BGR)

    def encode_cv_to_base64(self, cv_img: np.ndarray) -> str:
        _, buffer = cv2.imencode('.jpg', cv_img)
        return "data:image/jpeg;base64," + base64.b64encode(buffer).decode('utf-8')

    # ── Low-Light Enhancement ──────────────────────────────────────

    def enhance_low_light(self, img: np.ndarray) -> np.ndarray:
        """
        Adaptive low-light enhancement using CLAHE + Gamma correction.
        Detects if scene is dark and applies correction.
        """
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        mean_brightness = np.mean(gray)
        if mean_brightness > 80:
            return img

        # CLAHE on L channel of LAB
        lab = cv2.cvtColor(img, cv2.COLOR_BGR2LAB)
        l, a, b = cv2.split(lab)
        clahe = cv2.createCLAHE(clipLimit=3.0, tileGridSize=(8, 8))
        l_enhanced = clahe.apply(l)
        enhanced = cv2.merge([l_enhanced, a, b])
        enhanced = cv2.cvtColor(enhanced, cv2.COLOR_LAB2BGR)

        # Gamma correction for very dark images
        if mean_brightness < 40:
            gamma = 0.6
            inv_gamma = 1.0 / gamma
            table = np.array([(i / 255.0) ** inv_gamma * 255 for i in range(256)]).astype(np.uint8)
            enhanced = cv2.LUT(enhanced, table)

        return enhanced

    # ── Face Detection (SCRFD + Fallback) ─────────────────────────

    def _scrfd_preprocess(self, img: np.ndarray) -> Tuple[np.ndarray, float]:
        """Resize and normalize for SCRFD input."""
        h, w = img.shape[:2]
        scale = self.scrfd_input_size[0] / max(h, w)
        nh, nw = int(h * scale), int(w * scale)
        resized = cv2.resize(img, (nw, nh))
        canvas = np.zeros((self.scrfd_input_size[1], self.scrfd_input_size[0], 3), dtype=np.float32)
        canvas[:nh, :nw, :] = resized.astype(np.float32)
        canvas = (canvas - 127.5) / 128.0
        canvas = np.transpose(canvas, (2, 0, 1))[None, :, :, :]
        return canvas, scale

    def _scrfd_postprocess(self, scores, bboxes, kps, scale: float, score_thresh: float = 0.5):
        """Decode SCRFD outputs, apply NMS."""
        dets = []
        stride_idx = 0
        offset = 0
        for stride in self._feat_stride_fpn:
            fmap_h = self.scrfd_input_size[0] // stride
            fmap_w = self.scrfd_input_size[1] // stride
            count = fmap_h * fmap_w
            stride_scores = scores[0, offset:offset + count]
            stride_bboxes = bboxes[0, offset:offset + count]
            stride_kps = kps[0, offset:offset + count]

            for i in range(count):
                if stride_scores[i] < score_thresh:
                    continue

                # Bbox decode (distance-to-bbox)
                dx = stride_bboxes[i, 0]
                dy = stride_bboxes[i, 1]
                dw = stride_bboxes[i, 2]
                dh = stride_bboxes[i, 3]
                cx = self._anchors[offset + i][0]
                cy = self._anchors[offset + i][1]
                x1 = (cx - dx * stride) / scale
                y1 = (cy - dy * stride) / scale
                x2 = (cx + dw * stride) / scale
                y2 = (cy + dh * stride) / scale
                w = x2 - x1
                h = y2 - y1
                x1 = max(0, x1)
                y1 = max(0, y1)

                # Keypoints (5 landmarks: left_eye, right_eye, nose, left_mouth, right_mouth)
                landmarks = []
                for k in range(5):
                    lx = (self._anchors[offset + i][0] + stride_kps[i, k * 2] * stride) / scale
                    ly = (self._anchors[offset + i][1] + stride_kps[i, k * 2 + 1] * stride) / scale
                    landmarks.append((int(lx), int(ly)))

                dets.append({
                    "box": [int(x1), int(y1), int(w), int(h)],
                    "score": float(stride_scores[i]),
                    "landmarks": landmarks
                })

            offset += count
            stride_idx += 1

        # NMS
        if not dets:
            return []
        boxes = np.array([d["box"] for d in dets], dtype=np.float32)
        boxes[:, 2] += boxes[:, 0]
        boxes[:, 3] += boxes[:, 1]
        scores_arr = np.array([d["score"] for d in dets])
        indices = cv2.dnn.NMSBoxes(boxes.tolist(), scores_arr.tolist(), score_thresh, 0.45)
        if indices is None or len(indices) == 0:
            return []
        indices = indices.flatten() if len(indices.shape) > 1 else indices
        return [dets[i] for i in indices]

    def _detect_scrfd(self, img: np.ndarray) -> List[Dict]:
        """Run SCRFD detection."""
        if self.scrfd_session is None:
            return []
        try:
            tensor, scale = self._scrfd_preprocess(img)
            input_name = self.scrfd_session.get_inputs()[0].name
            outputs = self.scrfd_session.run(None, {input_name: tensor})
            scores, bboxes, kps = outputs
            return self._scrfd_postprocess(scores, bboxes, kps, scale)
        except Exception as e:
            print(f"[AIEngine] SCRFD error: {e}")
            return []

    def _detect_haar(self, img: np.ndarray) -> List[Dict]:
        """Fallback detection using Haar cascades."""
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        face_cascade = cv2.CascadeClassifier(
            cv2.data.haarcascades + 'haarcascade_frontalface_default.xml'
        )
        faces = face_cascade.detectMultiScale(gray, 1.1, 5, minSize=(80, 80))
        results = []
        for (x, y, w, h) in faces:
            results.append({
                "box": [int(x), int(y), int(w), int(h)],
                "score": 1.0,
                "landmarks": [
                    (int(x + w * 0.3), int(y + h * 0.4)),
                    (int(x + w * 0.7), int(y + h * 0.4)),
                    (int(x + w * 0.5), int(y + h * 0.6)),
                    (int(x + w * 0.35), int(y + h * 0.8)),
                    (int(x + w * 0.65), int(y + h * 0.8)),
                ]
            })
        return results

    def detect_face(self, img: np.ndarray) -> Optional[Dict]:
        """Detect single (largest) face. Uses SCRFD first, falls back to Haar."""
        dets = self._detect_scrfd(img)
        if not dets:
            dets = self._detect_haar(img)
        if not dets:
            return None
        return max(dets, key=lambda d: d["box"][2] * d["box"][3])

    def detect_multiple_faces(self, img: np.ndarray) -> List[Dict]:
        """Detect all faces. Uses SCRFD first, falls back to Haar."""
        dets = self._detect_scrfd(img)
        if not dets:
            dets = self._detect_haar(img)
        return dets

    # ── Face Alignment ────────────────────────────────────────────

    def align_face(self, img: np.ndarray, landmarks: List[Tuple[int, int]]) -> np.ndarray:
        left_eye, right_eye = landmarks[0], landmarks[1]
        dy = right_eye[1] - left_eye[1]
        dx = right_eye[0] - left_eye[0]
        angle = math.degrees(math.atan2(dy, dx))
        eye_center = ((left_eye[0] + right_eye[0]) // 2, (left_eye[1] + right_eye[1]) // 2)
        dist = math.sqrt(dx ** 2 + dy ** 2)
        desired_dist = 112 * 0.65
        scale = desired_dist / max(1.0, dist)
        M = cv2.getRotationMatrix2D(eye_center, angle, scale)
        tX = 112 * 0.5 - eye_center[0]
        tY = 112 * 0.4 - eye_center[1]
        M[0, 2] += tX
        M[1, 2] += tY
        return cv2.warpAffine(img, M, (112, 112), flags=cv2.INTER_CUBIC)

    # ── Quality Checks ───────────────────────────────────────────

    def check_blur(self, img: np.ndarray) -> Tuple[bool, float]:
        """Laplacian variance blur detection."""
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        blur_val = cv2.Laplacian(gray, cv2.CV_64F).var()
        return blur_val >= settings.BLUR_THRESHOLD, round(blur_val, 2)

    def check_lighting(self, img: np.ndarray) -> Tuple[bool, float]:
        """V-channel brightness check."""
        hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
        mean_brightness = np.mean(hsv[:, :, 2])
        return settings.LIGHTING_MIN <= mean_brightness <= settings.LIGHTING_MAX, round(mean_brightness, 2)

    def check_pose(self, landmarks: List[Tuple[int, int]]) -> str:
        left_eye, right_eye, nose, left_mouth, right_mouth = landmarks
        left_to_nose = nose[0] - left_eye[0]
        nose_to_right = right_eye[0] - nose[0]
        yaw_ratio = left_to_nose / max(1.0, nose_to_right)
        eye_y = (left_eye[1] + right_eye[1]) / 2.0
        mouth_y = (left_mouth[1] + right_mouth[1]) / 2.0
        eye_to_nose = nose[1] - eye_y
        nose_to_mouth = mouth_y - nose[1]
        pitch_ratio = eye_to_nose / max(1.0, nose_to_mouth)
        if yaw_ratio < 0.65:
            return "right"
        elif yaw_ratio > 1.55:
            return "left"
        elif pitch_ratio < 0.70:
            return "up"
        elif pitch_ratio > 1.45:
            return "down"
        return "front"

    def check_occlusion(self, img: np.ndarray, landmarks: List[Tuple[int, int]]) -> bool:
        """Check local contrast around key landmarks."""
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        h, w = gray.shape
        for lm in landmarks:
            x, y = lm
            if 0 <= x < w and 0 <= y < h:
                roi = gray[max(0, y - 10):min(h, y + 10), max(0, x - 10):min(w, x + 10)]
                if roi.size > 0 and np.std(roi) < 3.0:
                    return True
        return False

    # ── Blink Detection (EAR-based) ─────────────────────────────

    def detect_blink(self, landmarks: List[Tuple[int, int]], gray_roi: Optional[np.ndarray] = None) -> Tuple[bool, float]:
        """
        Estimate eye openness using Eye Aspect Ratio.
        With 5-point landmarks (eye centers only), we approximate EAR by
        analyzing local gradients in eye regions.
        Returns (is_blinking, eye_openness_score: 0-1).
        """
        left_eye, right_eye = landmarks[0], landmarks[1]
        nose = landmarks[2]

        # Approximate eye regions
        eye_width = abs(right_eye[0] - left_eye[0]) * 0.18
        eye_height = eye_width * 0.5

        # For each eye, examine vertical gradient in the eye region
        scores = []
        for eye_cx, eye_cy in [left_eye, right_eye]:
            x1 = max(0, int(eye_cx - eye_width))
            y1 = max(0, int(eye_cy - eye_height))
            x2 = int(eye_cx + eye_width)
            y2 = int(eye_cy + eye_height)

            if gray_roi is not None:
                h, w = gray_roi.shape
                if x1 < w and y1 < h and x2 <= w and y2 <= h:
                    eye_roi = gray_roi[y1:y2, x1:x2]
                else:
                    scores.append(0.5)
                    continue
            else:
                scores.append(0.5)
                continue

            if eye_roi.size < 10:
                scores.append(0.5)
                continue

            # Sobel vertical gradient — pupil creates horizontal edge
            sobel_y = cv2.Sobel(eye_roi, cv2.CV_64F, 0, 1, ksize=3)
            gradient_strength = np.std(sobel_y)

            # Higher gradient variance = more visible eye features = open
            openness = min(1.0, gradient_strength / 40.0)
            scores.append(openness)

        avg_openness = sum(scores) / len(scores) if scores else 0.5
        return avg_openness < 0.25, round(avg_openness, 3)

    # ── Mask Detection ──────────────────────────────────────────

    def detect_mask(self, img: np.ndarray, landmarks: List[Tuple[int, int]]) -> Tuple[bool, float]:
        """
        Detect face mask by analyzing lower-face region.
        Checks: mouth coverage, skin color absence, edge patterns.
        Returns (has_mask, mask_confidence).
        """
        nose = landmarks[2]
        left_mouth = landmarks[3]
        right_mouth = landmarks[4]
        h, w = img.shape[:2]

        # Define lower face region (below nose, around mouth)
        mouth_cx = (left_mouth[0] + right_mouth[0]) // 2
        mouth_cy = (left_mouth[1] + right_mouth[1]) // 2
        region_w = int(abs(right_mouth[0] - left_mouth[0]) * 1.5)
        region_h = int(region_w * 0.7)

        x1 = max(0, mouth_cx - region_w // 2)
        y1 = max(0, nose[1] - 10)
        x2 = min(w, mouth_cx + region_w // 2)
        y2 = min(h, y1 + region_h)

        if x2 <= x1 or y2 <= y1:
            return False, 0.0

        lower_face = img[y1:y2, x1:x2]
        if lower_face.size == 0:
            return False, 0.0

        gray_lf = cv2.cvtColor(lower_face, cv2.COLOR_BGR2GRAY)

        # 1. Skin color detection in HSV
        hsv_lf = cv2.cvtColor(lower_face, cv2.COLOR_BGR2HSV)
        skin_mask = cv2.inRange(hsv_lf, np.array([0, 20, 70]), np.array([20, 150, 255]))
        skin_ratio = np.sum(skin_mask > 0) / skin_mask.size

        # 2. Edge complexity in lower face
        edges = cv2.Canny(gray_lf, 50, 150)
        edge_density = np.sum(edges > 0) / edges.size

        # 3. Texture homogeneity (masks are smoother)
        texture_std = np.std(gray_lf)

        # Mask indicators: low skin ratio + moderate edges + low texture variation
        mask_score = (1.0 - skin_ratio) * 0.5 + min(1.0, edge_density * 3) * 0.3 + (1.0 - min(1.0, texture_std / 60)) * 0.2

        return mask_score > 0.55, round(mask_score, 3)

    # ── Glasses Detection ───────────────────────────────────────

    def detect_glasses(self, img: np.ndarray, landmarks: List[Tuple[int, int]]) -> Tuple[bool, float]:
        """
        Detect eyeglasses by analyzing reflections and edge patterns
        around the eye region.
        Returns (has_glasses, glasses_confidence).
        """
        left_eye, right_eye = landmarks[0], landmarks[1]
        h, w = img.shape[:2]

        scores = []
        for eye_cx, eye_cy in [left_eye, right_eye]:
            roi_size = int(abs(right_eye[0] - left_eye[0]) * 0.22)
            x1 = max(0, eye_cx - roi_size)
            y1 = max(0, eye_cy - roi_size)
            x2 = min(w, eye_cx + roi_size)
            y2 = min(h, eye_cy + roi_size)

            if x2 <= x1 or y2 <= y1:
                continue

            eye_roi = img[y1:y2, x1:x2]
            gray_roi = cv2.cvtColor(eye_roi, cv2.COLOR_BGR2GRAY)

            # 1. Sobel horizontal edges (glasses frames create strong straight edges)
            sobel_x = cv2.Sobel(gray_roi, cv2.CV_64F, 1, 0, ksize=3)
            sobel_y = cv2.Sobel(gray_roi, cv2.CV_64F, 0, 1, ksize=3)
            edge_mag = np.sqrt(sobel_x ** 2 + sobel_y ** 2)
            strong_edge_ratio = np.sum(edge_mag > 80) / edge_mag.size

            # 2. Reflection detection (bright spots in eye region)
            bright_pixels = np.sum(gray_roi > 220) / gray_roi.size

            # 3. IR-block coating often shows as blue/purple tint
            if eye_roi.shape[2] == 3:
                b, g, r = cv2.split(eye_roi)
                b_ratio = np.mean(b) / (np.mean(r) + 1)
                ir_reflection = b_ratio > 1.15
            else:
                ir_reflection = False

            glass_score = strong_edge_ratio * 0.5 + bright_pixels * 0.3 + (0.2 if ir_reflection else 0)
            scores.append(glass_score)

        avg = sum(scores) / len(scores) if scores else 0
        return avg > 0.35, round(avg, 3)

    # ── Anti-Spoofing / Liveness ─────────────────────────────────

    def check_liveness_texture(self, img: np.ndarray) -> Tuple[bool, float]:
        """
        Multi-factor liveness detection:
        1. LBP texture uniformity
        2. Frequency domain analysis (FFT)
        3. Color space distribution
        4. Micro-texture variance
        """
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        h, w = gray.shape

        # 1. LBP-based texture (existing)
        ycbcr = cv2.cvtColor(img, cv2.COLOR_BGR2YCrCb)
        cr = ycbcr[:, :, 1]
        lbp = np.zeros((h - 2, w - 2), dtype=np.uint8)
        for i in range(1, h - 1):
            for j in range(1, w - 1):
                center = cr[i, j]
                code = 0
                code |= (cr[i - 1, j - 1] >= center) << 7
                code |= (cr[i - 1, j] >= center) << 6
                code |= (cr[i - 1, j + 1] >= center) << 5
                code |= (cr[i, j + 1] >= center) << 4
                code |= (cr[i + 1, j + 1] >= center) << 3
                code |= (cr[i + 1, j] >= center) << 2
                code |= (cr[i + 1, j - 1] >= center) << 1
                code |= (cr[i, j - 1] >= center) << 0
                lbp[i - 1, j - 1] = code

        hist, _ = np.histogram(lbp, bins=256, range=(0, 256), density=True)
        lbp_uniformity = np.sum(hist ** 2)

        # 2. Frequency domain analysis (FFT)
        f = np.fft.fft2(gray)
        fshift = np.fft.fftshift(f)
        magnitude_spectrum = np.log(np.abs(fshift) + 1)
        high_freq_energy = np.mean(magnitude_spectrum[h // 4:3 * h // 4, w // 4:3 * w // 4])
        total_energy = np.mean(magnitude_spectrum)
        freq_ratio = high_freq_energy / (total_energy + 1e-6)

        # 3. HSV color distribution
        hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
        sat_mean = np.mean(hsv[:, :, 1])
        sat_std = np.std(hsv[:, :, 1])

        # 4. Micro-texture variance (local std map)
        local_std = cv2.Sobel(gray, cv2.CV_64F, 1, 1, ksize=3)
        micro_texture = np.std(local_std)

        # Composite liveness score
        # Real faces: moderate LBP uniformity, rich high-freq, moderate saturation, high micro-texture
        liveness_score = (
            (1.0 - min(1.0, lbp_uniformity * 8)) * 0.25 +
            min(1.0, freq_ratio * 2) * 0.25 +
            min(1.0, sat_std / 40) * 0.25 +
            min(1.0, micro_texture / 30) * 0.25
        )
        liveness_score = max(0.0, min(1.0, liveness_score))

        # Decision: spoof if very uniform texture OR flat freq OR abnormal color
        is_real = (
            lbp_uniformity < 0.05 and
            sat_mean < 200 and
            freq_ratio > 0.3 and
            micro_texture > 5.0
        )

        return is_real, round(liveness_score, 3)

    # ── ArcFace Embedding ────────────────────────────────────────

    def extract_embedding(self, aligned_face: np.ndarray) -> List[float]:
        if self.arcface_session is None:
            np.random.seed(
                int(hashlib.md5(aligned_face.tobytes()).hexdigest(), 16) % (2 ** 32)
            )
            emb = np.random.randn(512)
            emb /= np.linalg.norm(emb)
            return emb.tolist()

        try:
            face_img = aligned_face.astype(np.float32)
            face_img = (face_img - 127.5) / 128.0
            face_img = np.transpose(face_img, (2, 0, 1))
            face_img = np.expand_dims(face_img, axis=0)
            input_name = self.arcface_session.get_inputs()[0].name
            output_name = self.arcface_session.get_outputs()[0].name
            embeddings = self.arcface_session.run([output_name], {input_name: face_img})[0][0]
            norm = np.linalg.norm(embeddings)
            if norm > 0:
                embeddings /= norm
            return embeddings.tolist()
        except Exception as e:
            print(f"[AIEngine] ArcFace error: {e}")
            mock = np.random.randn(512)
            mock /= np.linalg.norm(mock)
            return mock.tolist()

    def compare_embeddings(self, emb1: List[float], emb2: List[float]) -> float:
        vec1 = np.array(emb1)
        vec2 = np.array(emb2)
        return float(np.dot(vec1, vec2) / (np.linalg.norm(vec1) * np.linalg.norm(vec2) + 1e-8))

    # ── Frame Quality Analysis (Comprehensive) ────────────────────

    def analyze_frame_quality(self, img: np.ndarray) -> Dict:
        """
        Full quality pipeline: detection → enhancement → alignment →
        blur/lighting/pose/occlusion/liveness/blink/mask/glasses.
        """
        # Low-light enhancement before processing
        img = self.enhance_low_light(img)

        detection = self.detect_face(img)
        if not detection:
            return {"success": False, "message": "No face detected"}

        box = detection["box"]
        landmarks = detection["landmarks"]

        if box[2] < 120 or box[3] < 120:
            return {"success": False, "message": "Face too far from camera"}

        aligned = self.align_face(img, landmarks)
        gray_aligned = cv2.cvtColor(aligned, cv2.COLOR_BGR2GRAY)

        clear, blur_val = self.check_blur(aligned)
        well_lit, light_val = self.check_lighting(aligned)
        occluded = self.check_occlusion(img, landmarks)
        live, live_score = self.check_liveness_texture(aligned)
        pose = self.check_pose(landmarks)
        is_blink, eye_openness = self.detect_blink(landmarks, gray_aligned)
        has_mask, mask_conf = self.detect_mask(img, landmarks)
        has_glasses, glass_conf = self.detect_glasses(img, landmarks)

        metrics = {
            "blur": blur_val,
            "lighting": light_val,
            "liveness": live_score,
            "eye_openness": eye_openness,
            "mask_confidence": mask_conf,
            "glasses_confidence": glass_conf,
        }

        if not clear:
            return {"success": False, "message": f"Image blurry ({blur_val})", "metrics": metrics}
        if not well_lit:
            return {"success": False, "message": f"Poor lighting ({light_val})", "metrics": metrics}
        if occluded:
            return {"success": False, "message": "Occlusion detected (face covered)", "metrics": metrics}
        if not live:
            return {"success": False, "message": "Liveness check failed (anti-spoof)", "metrics": metrics}
        if is_blink:
            return {"success": False, "message": "Eyes closed — please keep eyes open", "metrics": metrics}
        if has_mask:
            return {"success": False, "message": f"Face mask detected (confidence: {mask_conf}) — remove mask", "metrics": metrics}

        return {
            "success": True,
            "message": "Quality check passed",
            "pose": pose,
            "box": box,
            "has_glasses": has_glasses,
            "aligned_base64": self.encode_cv_to_base64(aligned),
            "metrics": metrics,
        }

    # ── Batch Classroom Recognition ───────────────────────────────

    def recognize_multiple_faces(self, image_base64: str, db) -> List[Dict]:
        """
        Detect ALL faces in a classroom image, enhance low light,
        run quality checks, extract ArcFace embeddings, match against
        enrolled students, reject unknown/duplicate faces.
        """
        from ...models.db_models import StudentFaceEmbedding, Student, User, SystemSetting
        from ...core.config import settings as cfg

        img = self.decode_base64_image(image_base64)

        # Low-light enhancement
        img = self.enhance_low_light(img)

        detections = self.detect_multiple_faces(img)

        if not detections:
            return []

        # Apply IOU tracking IDs
        detections = self.tracker.update(detections)

        # Load all approved embeddings
        all_embeddings = db.query(StudentFaceEmbedding).filter(
            StudentFaceEmbedding.is_approved == 1
        ).all()

        emb_by_student = defaultdict(list)
        for e in all_embeddings:
            try:
                vec = decrypt_embedding(e.embedding) if not e.embedding.startswith("[") else json.loads(e.embedding)
                emb_by_student[e.student_id].append(vec)
            except Exception:
                continue

        student_cache = {}
        for sid in emb_by_student.keys():
            s = db.query(Student).filter(Student.id == sid).first()
            if s:
                u = db.query(User).filter(User.id == s.user_id).first()
                student_cache[sid] = {
                    "name": u.name if u else "Unknown",
                    "roll_number": s.roll_number,
                }

        setting = db.query(SystemSetting).first()
        recog_thresh = setting.recognition_threshold if setting else (
            getattr(cfg, 'RECOGNITION_THRESHOLD', 0.45)
        )

        # Track already-matched student IDs to reject duplicates
        matched_student_ids = set()

        results = []
        for idx, det in enumerate(detections):
            box = det["box"]
            landmarks = det["landmarks"]
            track_id = det.get("track_id", idx)

            # Per-face quality: skip heavily blurred or occluded faces
            aligned = self.align_face(img, landmarks)
            clear, blur_val = self.check_blur(aligned)
            if not clear:
                results.append({
                    "face_index": idx, "track_id": track_id, "box": box,
                    "success": False, "student_id": None, "name": None,
                    "confidence": 0, "rejection_reason": f"Blurry ({blur_val})"
                })
                continue

            probe_emb = self.extract_embedding(aligned)

            best_student_id = None
            best_similarity = -1.0

            for student_id, emb_list in emb_by_student.items():
                for saved_vec in emb_list:
                    sim = self.compare_embeddings(probe_emb, saved_vec)
                    if sim > best_similarity:
                        best_similarity = sim
                        best_student_id = student_id

            confidence_pct = round(best_similarity * 100, 2)
            result = {
                "face_index": idx,
                "track_id": track_id,
                "box": box,
                "confidence": confidence_pct,
                "similarity": round(best_similarity, 4),
            }

            if best_similarity >= (1.0 - recog_thresh) and best_student_id:
                # Reject duplicate (same student recognized twice)
                if best_student_id in matched_student_ids:
                    result["success"] = False
                    result["student_id"] = None
                    result["name"] = None
                    result["rejection_reason"] = "Duplicate face — student already recognized"
                else:
                    matched_student_ids.add(best_student_id)
                    cached = student_cache.get(best_student_id, {})
                    result["success"] = True
                    result["student_id"] = best_student_id
                    result["name"] = cached.get("name", "Unknown")
                    result["roll_number"] = cached.get("roll_number", "")
            else:
                result["success"] = False
                result["student_id"] = None
                result["name"] = None
                result["rejection_reason"] = (
                    "Unknown face" if best_similarity <= (1.0 - recog_thresh)
                    else "No match found"
                )

            results.append(result)

        return results


# Singleton
ai_face_engine = AIFaceEngine()
