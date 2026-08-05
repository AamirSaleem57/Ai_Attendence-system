<?php
ob_start();
error_reporting(0);
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");
header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    ob_clean();
    http_response_code(200);
    exit();
}

require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/auth_helper.php';

$authUser = validateToken($conn);
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $search = $_GET['search'] ?? '';
        $sql = "SELECT s.*, u.name, u.email, u.phone, u.photo, u.is_active,
                       (SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.id) as course_count
                FROM students s
                JOIN users u ON u.id = s.user_id";

        if (!empty($search)) {
            $searchParam = "%$search%";
            $sql .= " WHERE u.name LIKE ? OR u.email LIKE ? OR s.student_code LIKE ?";
            $stmt = $conn->prepare($sql . " ORDER BY u.name ASC");
            $stmt->bind_param("sss", $searchParam, $searchParam, $searchParam);
        } else {
            $stmt = $conn->prepare($sql . " ORDER BY u.name ASC");
        }

        $stmt->execute();
        $result = $stmt->get_result();
        $students = [];
        while ($row = $result->fetch_assoc()) {
            $students[] = $row;
        }
        jsonResponse(['success' => true, 'data' => $students]);

    case 'POST':
        $input = getJsonInput();

        if (empty($input['name']) || empty($input['email']) || empty($input['student_code'])) {
            jsonResponse(['success' => false, 'message' => 'Name, email, and student code required'], 400);
        }

        $defaultPassword = md5('student123');
        $phone = $input['phone'] ?? '';
        $photo = $input['photo'] ?? '';
        $department = $input['department'] ?? '';
        $year = $input['year'] ?? '1';
        $semester = $input['semester'] ?? 1;
        $guardianName = $input['guardian_name'] ?? '';
        $guardianPhone = $input['guardian_phone'] ?? '';
        $address = $input['address'] ?? '';
        $facePhoto = $input['face_photo'] ?? '';
        $faceEncoding = $input['face_encoding'] ?? '';

        $conn->begin_transaction();
        try {
            $stmt = $conn->prepare("INSERT INTO users (role, name, email, password_hash, phone, photo) VALUES ('student', ?, ?, ?, ?, ?)");
            $stmt->bind_param("sssss", $input['name'], $input['email'], $defaultPassword, $phone, $photo);
            $stmt->execute();
            $userId = $conn->insert_id;

            $stmt = $conn->prepare("INSERT INTO students (user_id, student_code, department, year, semester, guardian_name, guardian_phone, address, face_photo, face_encoding) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)");
            $stmt->bind_param("isssisssss", $userId, $input['student_code'], $department, $year, $semester, $guardianName, $guardianPhone, $address, $facePhoto, $faceEncoding);
            $stmt->execute();
            $studentId = $conn->insert_id;

            $conn->commit();
            logAudit($conn, $authUser['id'], 'create_student', "Created student {$input['name']} ({$input['student_code']})");
            jsonResponse(['success' => true, 'message' => 'Student created', 'student_id' => $studentId]);
        } catch (Exception $e) {
            $conn->rollback();
            jsonResponse(['success' => false, 'message' => 'Database error: ' . $e->getMessage()], 500);
        }

    case 'PUT':
        $input = getJsonInput();
        $id = $input['id'] ?? $_GET['id'] ?? 0;

        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Student ID required'], 400);
        }

        $conn->begin_transaction();
        try {
            $stmt = $conn->prepare("SELECT user_id FROM students WHERE id = ?");
            $stmt->bind_param("i", $id);
            $stmt->execute();
            $student = $stmt->get_result()->fetch_assoc();

            if (!$student) {
                jsonResponse(['success' => false, 'message' => 'Student not found'], 404);
            }

            $userId = $student['user_id'];
            $userFields = [];
            $userParams = [];
            $userTypes = '';

            if (!empty($input['name'])) { $userFields[] = "name = ?"; $userParams[] = $input['name']; $userTypes .= 's'; }
            if (!empty($input['email'])) { $userFields[] = "email = ?"; $userParams[] = $input['email']; $userTypes .= 's'; }
            if (!empty($input['phone'])) { $userFields[] = "phone = ?"; $userParams[] = $input['phone']; $userTypes .= 's'; }
            if (!empty($input['photo'])) { $userFields[] = "photo = ?"; $userParams[] = $input['photo']; $userTypes .= 's'; }

            if (!empty($userFields)) {
                $userParams[] = $userId;
                $userTypes .= 'i';
                $stmt = $conn->prepare("UPDATE users SET " . implode(', ', $userFields) . " WHERE id = ?");
                $stmt->bind_param($userTypes, ...$userParams);
                $stmt->execute();
            }

            $studentFields = [];
            $studentParams = [];
            $studentTypes = '';

            if (!empty($input['student_code'])) { $studentFields[] = "student_code = ?"; $studentParams[] = $input['student_code']; $studentTypes .= 's'; }
            if (!empty($input['department'])) { $studentFields[] = "department = ?"; $studentParams[] = $input['department']; $studentTypes .= 's'; }
            if (!empty($input['year'])) { $studentFields[] = "year = ?"; $studentParams[] = $input['year']; $studentTypes .= 's'; }
            if (!empty($input['semester'])) { $studentFields[] = "semester = ?"; $studentParams[] = $input['semester']; $studentTypes .= 'i'; }
            if (!empty($input['guardian_name'])) { $studentFields[] = "guardian_name = ?"; $studentParams[] = $input['guardian_name']; $studentTypes .= 's'; }
            if (!empty($input['guardian_phone'])) { $studentFields[] = "guardian_phone = ?"; $studentParams[] = $input['guardian_phone']; $studentTypes .= 's'; }
            if (!empty($input['address'])) { $studentFields[] = "address = ?"; $studentParams[] = $input['address']; $studentTypes .= 's'; }
            if (!empty($input['face_photo'])) { $studentFields[] = "face_photo = ?"; $studentParams[] = $input['face_photo']; $studentTypes .= 's'; }
            if (!empty($input['face_encoding'])) { $studentFields[] = "face_encoding = ?"; $studentParams[] = $input['face_encoding']; $studentTypes .= 's'; }

            if (!empty($studentFields)) {
                $studentParams[] = $id;
                $studentTypes .= 'i';
                $stmt = $conn->prepare("UPDATE students SET " . implode(', ', $studentFields) . " WHERE id = ?");
                $stmt->bind_param($studentTypes, ...$studentParams);
                $stmt->execute();
            }

            $conn->commit();
            logAudit($conn, $authUser['id'], 'update_student', "Updated student ID $id");
            jsonResponse(['success' => true, 'message' => 'Student updated']);
        } catch (Exception $e) {
            $conn->rollback();
            jsonResponse(['success' => false, 'message' => 'Database error: ' . $e->getMessage()], 500);
        }

    case 'DELETE':
        $id = $_GET['id'] ?? 0;
        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Student ID required'], 400);
        }

        $stmt = $conn->prepare("SELECT user_id, student_code FROM students WHERE id = ?");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $student = $stmt->get_result()->fetch_assoc();

        if (!$student) {
            jsonResponse(['success' => false, 'message' => 'Student not found'], 404);
        }

        $conn->begin_transaction();
        try {
            $stmt = $conn->prepare("DELETE FROM students WHERE id = ?");
            $stmt->bind_param("i", $id);
            $stmt->execute();

            $stmt = $conn->prepare("DELETE FROM users WHERE id = ?");
            $stmt->bind_param("i", $student['user_id']);
            $stmt->execute();

            $conn->commit();
            logAudit($conn, $authUser['id'], 'delete_student', "Deleted student {$student['student_code']}");
            jsonResponse(['success' => true, 'message' => 'Student deleted']);
        } catch (Exception $e) {
            $conn->rollback();
            jsonResponse(['success' => false, 'message' => 'Database error: ' . $e->getMessage()], 500);
        }

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>