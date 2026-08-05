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
        $sql = "SELECT t.*, u.name, u.email, u.phone, u.photo, u.is_active,
                       (SELECT COUNT(*) FROM timetable tt WHERE tt.teacher_id = t.id) as course_count
                FROM teachers t
                JOIN users u ON u.id = t.user_id";

        if (!empty($search)) {
            $searchParam = "%$search%";
            $sql .= " WHERE u.name LIKE ? OR u.email LIKE ? OR t.teacher_code LIKE ?";
            $stmt = $conn->prepare($sql . " ORDER BY u.name ASC");
            $stmt->bind_param("sss", $searchParam, $searchParam, $searchParam);
        } else {
            $stmt = $conn->prepare($sql . " ORDER BY u.name ASC");
        }

        $stmt->execute();
        $result = $stmt->get_result();
        $teachers = [];
        while ($row = $result->fetch_assoc()) {
            $teachers[] = $row;
        }
        jsonResponse(['success' => true, 'data' => $teachers]);

    case 'POST':
        $input = getJsonInput();

        if (empty($input['name']) || empty($input['email']) || empty($input['teacher_code'])) {
            jsonResponse(['success' => false, 'message' => 'Name, email, and teacher code required'], 400);
        }

        $defaultPassword = md5('teacher123');
        $phone = $input['phone'] ?? '';
        $photo = $input['photo'] ?? '';
        $department = $input['department'] ?? '';
        $qualification = $input['qualification'] ?? '';
        $joiningDate = !empty($input['joining_date']) ? $input['joining_date'] : null;

        $conn->begin_transaction();
        try {
            $stmt = $conn->prepare("INSERT INTO users (role, name, email, password_hash, phone, photo) VALUES ('teacher', ?, ?, ?, ?, ?)");
            $stmt->bind_param("sssss", $input['name'], $input['email'], $defaultPassword, $phone, $photo);
            $stmt->execute();
            $userId = $conn->insert_id;

            $stmt = $conn->prepare("INSERT INTO teachers (user_id, teacher_code, department, qualification, joining_date) VALUES (?, ?, ?, ?, ?)");
            $stmt->bind_param("issss", $userId, $input['teacher_code'], $department, $qualification, $joiningDate);
            $stmt->execute();
            $teacherId = $conn->insert_id;

            $conn->commit();
            logAudit($conn, $authUser['id'], 'create_teacher', "Created teacher {$input['name']} ({$input['teacher_code']})");
            jsonResponse(['success' => true, 'message' => 'Teacher created', 'teacher_id' => $teacherId]);
        } catch (Exception $e) {
            $conn->rollback();
            jsonResponse(['success' => false, 'message' => 'Database error: ' . $e->getMessage()], 500);
        }

    case 'PUT':
        $input = getJsonInput();
        $id = $input['id'] ?? $_GET['id'] ?? 0;

        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Teacher ID required'], 400);
        }

        $conn->begin_transaction();
        try {
            $stmt = $conn->prepare("SELECT user_id FROM teachers WHERE id = ?");
            $stmt->bind_param("i", $id);
            $stmt->execute();
            $teacher = $stmt->get_result()->fetch_assoc();

            if (!$teacher) {
                jsonResponse(['success' => false, 'message' => 'Teacher not found'], 404);
            }

            $userId = $teacher['user_id'];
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

            $teacherFields = [];
            $teacherParams = [];
            $teacherTypes = '';

            if (!empty($input['teacher_code'])) { $teacherFields[] = "teacher_code = ?"; $teacherParams[] = $input['teacher_code']; $teacherTypes .= 's'; }
            if (!empty($input['department'])) { $teacherFields[] = "department = ?"; $teacherParams[] = $input['department']; $teacherTypes .= 's'; }
            if (!empty($input['qualification'])) { $teacherFields[] = "qualification = ?"; $teacherParams[] = $input['qualification']; $teacherTypes .= 's'; }
            if (!empty($input['joining_date'])) { $teacherFields[] = "joining_date = ?"; $teacherParams[] = $input['joining_date']; $teacherTypes .= 's'; }

            if (!empty($teacherFields)) {
                $teacherParams[] = $id;
                $teacherTypes .= 'i';
                $stmt = $conn->prepare("UPDATE teachers SET " . implode(', ', $teacherFields) . " WHERE id = ?");
                $stmt->bind_param($teacherTypes, ...$teacherParams);
                $stmt->execute();
            }

            $conn->commit();
            logAudit($conn, $authUser['id'], 'update_teacher', "Updated teacher ID $id");
            jsonResponse(['success' => true, 'message' => 'Teacher updated']);
        } catch (Exception $e) {
            $conn->rollback();
            jsonResponse(['success' => false, 'message' => 'Database error: ' . $e->getMessage()], 500);
        }

    case 'DELETE':
        $id = $_GET['id'] ?? 0;
        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Teacher ID required'], 400);
        }

        $stmt = $conn->prepare("SELECT user_id, teacher_code FROM teachers WHERE id = ?");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $teacher = $stmt->get_result()->fetch_assoc();

        if (!$teacher) {
            jsonResponse(['success' => false, 'message' => 'Teacher not found'], 404);
        }

        $conn->begin_transaction();
        try {
            $stmt = $conn->prepare("DELETE FROM teachers WHERE id = ?");
            $stmt->bind_param("i", $id);
            $stmt->execute();

            $stmt = $conn->prepare("DELETE FROM users WHERE id = ?");
            $stmt->bind_param("i", $teacher['user_id']);
            $stmt->execute();

            $conn->commit();
            logAudit($conn, $authUser['id'], 'delete_teacher', "Deleted teacher {$teacher['teacher_code']}");
            jsonResponse(['success' => true, 'message' => 'Teacher deleted']);
        } catch (Exception $e) {
            $conn->rollback();
            jsonResponse(['success' => false, 'message' => 'Database error: ' . $e->getMessage()], 500);
        }

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>