# AI Smart Attendance System — Complete Setup Guide

## System Architecture

```
Flutter App (Android / Web / Windows)
    ↓ HTTP/REST
PHP Backend (XAMPP) ─── MySQL Database
    ↓
Python AI Backend (Flask / DeepFace)
```

---

## Step 1: XAMPP Setup

1. Download and install [XAMPP](https://www.apachefriends.org/)
2. Open **XAMPP Control Panel** → Start **Apache** and **MySQL**
3. Open browser → `http://localhost/phpmyadmin`
4. Click **Import** → Choose `database/ai_attendance_db.sql` → **Go**
5. Copy the `php_backend/` folder to `C:/xampp/htdocs/ai_attendance/`

**Verify:** Visit `http://localhost/ai_attendance/api/health.php` (create this file if needed)

> **Troubleshooting:** If you get a DB connection error, edit `php_backend/config/db.php` with your MySQL credentials (default: root / empty password).

---

## Step 2: Python AI Backend

```bash
# Navigate to Python directory
cd python_backend

# Install dependencies
pip install -r requirements.txt

# Run the server
python app.py
```

**Expected output:**
```
==================================================
AI Attendance – Face Recognition Backend
Known faces directory: .../python_backend/known_faces
==================================================
 * Running on http://0.0.0.0:5000
```

**Verify:** Open `http://localhost:5000/health` in browser → should return:
```json
{"status": "running", "message": "AI Backend Active"}
```

> **Note:** The first time you call `/recognize-face`, DeepFace will download the VGG-Face model weights (~100MB). This is normal — subsequent calls are fast.

> **Common issue:** `ImportError: No module named 'deepface'` — run `pip install -r requirements.txt` again. If on Windows with Python 3.11+, use `pip install tf-keras` first.

---

## Step 3: Flutter App

### Prerequisites
- Install [Flutter SDK](https://flutter.dev/docs/get-started/install) (version 3.0+)
- Run `flutter doctor` to verify setup

### Setup

```bash
# Go to project root
cd ai_attendance_flutter

# Get dependencies
flutter pub get

# Run for Web (easiest for testing)
flutter run -d chrome

# Run for Windows
flutter run -d windows

# Run for Android (connected device or emulator)
flutter run
```

### Configuration

Edit `lib/config/app_config.dart` if your backend URLs differ:

```dart
static const String phpBaseUrl = 'http://localhost/ai_attendance/api/';  // PHP
static const String pythonBaseUrl = 'http://localhost:5000';             // Python
```

> For Android emulator, change `localhost` to `10.0.2.2`
> For physical Android device, use your computer's LAN IP (e.g., `192.168.1.100`)

---

## Step 4: Test Login

### Default Admin Account
| Field    | Value              |
|----------|--------------------|
| Email    | admin@school.com   |
| Password | admin123           |

### Create Teacher / Student Accounts
1. Login as **Admin** (admin@school.com / admin123)
2. Go to **Students** tab → tap **+** → fill form
3. Go to **Teachers** tab → tap **+** → fill form
4. Go to **More** → **Manage Courses** → add courses
5. Go to **More** → **Timetable** → assign course to teacher

### Default Passwords for Created Users
- Teacher default: `teacher123`
- Student default: `student123`

---

## Step 5: Test Face Recognition

### Full Face Recognition Flow

1. **Login as Admin** → **Students** tab
2. Tap **+** to add a student (fill name, email, student code)
3. Tap the **face icon** (👤) on the student tile
4. Camera opens → capture the student's face
5. Face is saved to `python_backend/known_faces/{student_code}.jpg`

6. **Login as Teacher** → create teacher account via Admin first
7. Go to **Attendance** tab (bottom nav, 2nd icon)
8. Select a course from the dropdown
9. Tap **"Capture & Recognize Face"**
10. Camera opens → capture the registered student's face
11. ✓ Student name appears with confidence % → marked as Present
12. Tap status chip to toggle: Present → Absent → Late → Excused
13. Tap **"Submit Attendance"** → records saved to database

---

## Project Structure

```
ai_attendance/
├── lib/
│   ├── main.dart                    # App entry point
│   ├── config/app_config.dart       # URLs, colors, constants
│   ├── auth/role_selection.dart     # Role selection screen
│   ├── models/                      # Data models (7 files)
│   ├── services/                    # API services (3 files)
│   ├── providers/                   # State management
│   ├── widgets/                     # Reusable widgets (4 files)
│   ├── admin/                       # Admin screens (10 files)
│   ├── teacher/                     # Teacher screens (9 files)
│   └── student/                     # Student screens (8 files)
├── php_backend/
│   ├── config/db.php                # MySQL connection
│   └── api/                         # PHP REST endpoints (9 files)
├── python_backend/
│   ├── app.py                       # Flask server
│   ├── face_recognition_module.py    # DeepFace integration
│   ├── requirements.txt
│   └── known_faces/                 # Stored face images
├── database/
│   └── ai_attendance_db.sql         # Database schema + default data
├── pubspec.yaml
└── SETUP_GUIDE.md
```

---

## Common Errors & Fixes

### CORS Error (PHP)
```
Access to XMLHttpRequest at 'http://localhost/...' has been blocked by CORS policy
```
**Fix:** Ensure `php_backend/config/db.php` has these headers:
```php
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
```

### Camera Not Working on Web
```
The camera API is only available on secure origins (HTTPS) or localhost.
```
**Fix:** Only use `localhost` for web camera testing, or deploy with HTTPS.

### DeepFace First-Run Slow
```
First call to /recognize-face takes 1-2 minutes
```
**Expected:** DeepFace downloads VGG-Face model weights on first use. Subsequent calls take 2-5 seconds.

### Flutter Build Errors
```
Error: Cannot find module '...'
```
**Fix:** Run `flutter clean` then `flutter pub get` again.

### PHP "No input file specified"
```
http://localhost/ai_attendance/api/login.php
```
**Fix:** Make sure you copied the `php_backend/` contents to `C:/xampp/htdocs/ai_attendance/` (not the folder itself, but its contents — i.e., the `api/` and `config/` folders should be directly inside `C:/xampp/htdocs/ai_attendance/`).

---

## API Endpoints Summary

### PHP Backend (`http://localhost/ai_attendance/api/`)
| Endpoint | Methods | Auth | Description |
|----------|---------|------|-------------|
| `login.php` | POST | No | Login, returns Bearer token |
| `students.php` | GET/POST/PUT/DELETE | Yes | Student CRUD |
| `teachers.php` | GET/POST/PUT/DELETE | Yes | Teacher CRUD |
| `courses.php` | GET/POST/PUT/DELETE | Yes | Course CRUD |
| `timetable.php` | GET/POST/PUT/DELETE | Yes | Timetable slots |
| `attendance.php` | GET/POST/PUT | Yes | Attendance records |
| `leave_requests.php` | GET/POST/PUT | Yes | Leave management |
| `notifications.php` | GET/POST/PUT | Yes | Notifications |
| `audit_logs.php` | GET/POST | Yes | Activity audit trail |

### Python AI Backend (`http://localhost:5000`)
| Endpoint | Method | Body | Description |
|----------|--------|------|-------------|
| `/health` | GET | — | Health check |
| `/register-face` | POST | `{student_id, image}` | Store face (base64) |
| `/recognize-face` | POST | `{image}` | Match face against DB |
| `/delete-face` | POST | `{student_id}` | Remove stored face |

---

## Verification Checklist

- [ ] XAMPP Apache + MySQL running
- [ ] Database imported (ai_attendance_db.sql)
- [ ] PHP folder in htdocs
- [ ] Python backend running on port 5000
- [ ] `pip install -r requirements.txt` completed
- [ ] Flutter `pub get` succeeded
- [ ] Admin login works (admin@school.com / admin123)
- [ ] Can add students/teachers/courses
- [ ] Can register face for a student
- [ ] Teacher can mark attendance via face recognition
- [ ] Attendance records visible in reports
- [ ] Leave requests flow works
- [ ] Notifications appear for users

---

**✅ System Complete — Ready for FYP Presentation**
