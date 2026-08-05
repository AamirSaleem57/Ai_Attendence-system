<?php
ob_start();
error_reporting(0);
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");
header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(200); exit(); }

require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/auth_helper.php';

$authUser = validateToken($conn);
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $sql = "SELECT c.*,
                       (SELECT COUNT(*) FROM enrollments e WHERE e.course_id = c.id) as student_count,
                       (SELECT COUNT(*) FROM timetable t WHERE t.course_id = c.id) as schedule_count
                FROM courses c
                ORDER BY c.name ASC";

        $stmt = $conn->prepare($sql);
        $stmt->execute();
        $result = $stmt->get_result();
        $courses = [];
        while ($row = $result->fetch_assoc()) {
            $courses[] = $row;
        }
        jsonResponse(['success' => true, 'data' => $courses]);
        break;

    case 'POST':
        $input = getJsonInput();

        if (empty($input['name']) || empty($input['code'])) {
            jsonResponse(['success' => false, 'message' => 'Course name and code required'], 400);
        }

        $description = $input['description'] ?? '';
        $credits = $input['credits'] ?? 3;
        $department = $input['department'] ?? '';
        $stmt = $conn->prepare("INSERT INTO courses (name, code, description, credits, department) VALUES (?, ?, ?, ?, ?)");
        $stmt->bind_param("sssis", $input['name'], $input['code'], $description, $credits, $department);
        $stmt->execute();
        $courseId = $conn->insert_id;

        logAudit($conn, $authUser['id'], 'create_course', "Created course {$input['name']} ({$input['code']})");
        jsonResponse(['success' => true, 'message' => 'Course created', 'course_id' => $courseId]);
        break;

    case 'PUT':
        $input = getJsonInput();
        $id = $input['id'] ?? $_GET['id'] ?? 0;

        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Course ID required'], 400);
        }

        $fields = [];
        $params = [];
        $types = '';

        if (!empty($input['name'])) { $fields[] = "name = ?"; $params[] = $input['name']; $types .= 's'; }
        if (!empty($input['code'])) { $fields[] = "code = ?"; $params[] = $input['code']; $types .= 's'; }
        if (isset($input['description'])) { $fields[] = "description = ?"; $params[] = $input['description']; $types .= 's'; }
        if (isset($input['credits'])) { $fields[] = "credits = ?"; $params[] = $input['credits']; $types .= 'i'; }
        if (!empty($input['department'])) { $fields[] = "department = ?"; $params[] = $input['department']; $types .= 's'; }
        if (isset($input['is_active'])) { $fields[] = "is_active = ?"; $params[] = $input['is_active']; $types .= 'i'; }

        if (empty($fields)) {
            jsonResponse(['success' => false, 'message' => 'No fields to update'], 400);
        }

        $params[] = $id;
        $types .= 'i';
        $stmt = $conn->prepare("UPDATE courses SET " . implode(', ', $fields) . " WHERE id = ?");
        $stmt->bind_param($types, ...$params);
        $stmt->execute();

        logAudit($conn, $authUser['id'], 'update_course', "Updated course ID $id");
        jsonResponse(['success' => true, 'message' => 'Course updated']);
        break;

    case 'DELETE':
        $id = $_GET['id'] ?? 0;
        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Course ID required'], 400);
        }

        $stmt = $conn->prepare("SELECT name, code FROM courses WHERE id = ?");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $course = $stmt->get_result()->fetch_assoc();

        if (!$course) {
            jsonResponse(['success' => false, 'message' => 'Course not found'], 404);
        }

        $stmt = $conn->prepare("DELETE FROM courses WHERE id = ?");
        $stmt->bind_param("i", $id);
        $stmt->execute();

        logAudit($conn, $authUser['id'], 'delete_course', "Deleted course {$course['name']} ({$course['code']})");
        jsonResponse(['success' => true, 'message' => 'Course deleted']);
        break;

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>
