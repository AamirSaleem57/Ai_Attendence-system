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
        $teacherId = $_GET['teacher_id'] ?? '';
        $day = $_GET['day'] ?? '';

        $sql = "SELECT tt.*, c.name as course_name, c.code as course_code,
                       u.name as teacher_name, t.teacher_code
                FROM timetable tt
                JOIN courses c ON c.id = tt.course_id
                JOIN teachers t ON t.id = tt.teacher_id
                JOIN users u ON u.id = t.user_id";

        $conditions = [];
        $params = [];
        $types = '';

        if (!empty($teacherId)) {
            $conditions[] = "tt.teacher_id = ?";
            $params[] = $teacherId;
            $types .= 'i';
        }

        if (!empty($day)) {
            $conditions[] = "tt.day_of_week = ?";
            $params[] = $day;
            $types .= 's';
        }

        if (!empty($conditions)) {
            $sql .= " WHERE " . implode(' AND ', $conditions);
        }

        $sql .= " ORDER BY FIELD(tt.day_of_week, 'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'), tt.start_time ASC";

        $stmt = $conn->prepare($sql);
        if (!empty($params)) {
            $stmt->bind_param($types, ...$params);
        }
        $stmt->execute();
        $result = $stmt->get_result();
        $rows = [];
        while ($row = $result->fetch_assoc()) {
            $rows[] = $row;
        }
        jsonResponse(['success' => true, 'data' => $rows]);
        break;

    case 'POST':
        $input = getJsonInput();

        if (empty($input['course_id']) || empty($input['teacher_id']) || empty($input['day_of_week']) || empty($input['start_time']) || empty($input['end_time'])) {
            jsonResponse(['success' => false, 'message' => 'course_id, teacher_id, day_of_week, start_time, end_time required'], 400);
        }

        $room = $input['room'] ?? '';
        $stmt = $conn->prepare("INSERT INTO timetable (course_id, teacher_id, day_of_week, start_time, end_time, room) VALUES (?, ?, ?, ?, ?, ?)");
        $stmt->bind_param("iissss", $input['course_id'], $input['teacher_id'], $input['day_of_week'], $input['start_time'], $input['end_time'], $room);
        $stmt->execute();
        $timetableId = $conn->insert_id;

        logAudit($conn, $authUser['id'], 'create_timetable', "Created timetable slot ID $timetableId");
        jsonResponse(['success' => true, 'message' => 'Timetable slot created', 'timetable_id' => $timetableId]);
        break;

    case 'PUT':
        $input = getJsonInput();
        $id = $input['id'] ?? $_GET['id'] ?? 0;

        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Timetable ID required'], 400);
        }

        $fields = [];
        $params = [];
        $types = '';

        if (!empty($input['course_id'])) { $fields[] = "course_id = ?"; $params[] = $input['course_id']; $types .= 'i'; }
        if (!empty($input['teacher_id'])) { $fields[] = "teacher_id = ?"; $params[] = $input['teacher_id']; $types .= 'i'; }
        if (!empty($input['day_of_week'])) { $fields[] = "day_of_week = ?"; $params[] = $input['day_of_week']; $types .= 's'; }
        if (!empty($input['start_time'])) { $fields[] = "start_time = ?"; $params[] = $input['start_time']; $types .= 's'; }
        if (!empty($input['end_time'])) { $fields[] = "end_time = ?"; $params[] = $input['end_time']; $types .= 's'; }
        if (isset($input['room'])) { $fields[] = "room = ?"; $params[] = $input['room']; $types .= 's'; }
        if (isset($input['is_active'])) { $fields[] = "is_active = ?"; $params[] = $input['is_active']; $types .= 'i'; }

        if (empty($fields)) {
            jsonResponse(['success' => false, 'message' => 'No fields to update'], 400);
        }

        $params[] = $id;
        $types .= 'i';
        $stmt = $conn->prepare("UPDATE timetable SET " . implode(', ', $fields) . " WHERE id = ?");
        $stmt->bind_param($types, ...$params);
        $stmt->execute();

        logAudit($conn, $authUser['id'], 'update_timetable', "Updated timetable slot ID $id");
        jsonResponse(['success' => true, 'message' => 'Timetable slot updated']);
        break;

    case 'DELETE':
        $id = $_GET['id'] ?? 0;
        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Timetable ID required'], 400);
        }

        $stmt = $conn->prepare("DELETE FROM timetable WHERE id = ?");
        $stmt->bind_param("i", $id);
        $stmt->execute();

        logAudit($conn, $authUser['id'], 'delete_timetable', "Deleted timetable slot ID $id");
        jsonResponse(['success' => true, 'message' => 'Timetable slot deleted']);
        break;

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>
