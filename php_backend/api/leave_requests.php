<?php
ob_start();
error_reporting(0);
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");
header("Access-Control-Allow-Methods: GET, POST, PUT, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(200); exit(); }

require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/auth_helper.php';

$authUser = validateToken($conn);

// Auto-create leave_requests table if not exists
$conn->query("
    CREATE TABLE IF NOT EXISTS leave_requests (
        id INT AUTO_INCREMENT PRIMARY KEY,
        student_id INT NOT NULL,
        course_id INT DEFAULT NULL,
        from_date DATE NOT NULL,
        to_date DATE NOT NULL,
        reason TEXT NOT NULL,
        status ENUM('pending', 'approved', 'rejected') DEFAULT 'pending',
        remarks TEXT DEFAULT NULL,
        reviewed_by INT DEFAULT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
        FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE SET NULL,
        FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL
    )
");

$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $studentId = $_GET['student_id'] ?? '';
        $status = $_GET['status'] ?? '';
        $teacherId = $_GET['teacher_id'] ?? '';

        $sql = "SELECT lr.*, u.name as student_name, s.student_code, s.department,
                       c.name as course_name
                FROM leave_requests lr
                JOIN students s ON s.id = lr.student_id
                JOIN users u ON u.id = s.user_id
                LEFT JOIN courses c ON c.id = lr.course_id";

        $conditions = [];
        $params = [];
        $types = '';

        if (!empty($studentId)) {
            $conditions[] = "lr.student_id = ?";
            $params[] = $studentId;
            $types .= 'i';
        }

        if (!empty($status)) {
            $conditions[] = "lr.status = ?";
            $params[] = $status;
            $types .= 's';
        }

        if (!empty($teacherId)) {
            $sql .= " JOIN timetable tt ON tt.course_id = lr.course_id AND tt.teacher_id = ?";
            $params[] = $teacherId;
            $types .= 'i';
        }

        if (!empty($conditions)) {
            $sql .= " WHERE " . implode(' AND ', $conditions);
        }

        $sql .= " ORDER BY lr.created_at DESC";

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

        if (empty($input['student_id']) || empty($input['from_date']) || empty($input['to_date']) || empty($input['reason'])) {
            jsonResponse(['success' => false, 'message' => 'student_id, from_date, to_date, reason required'], 400);
        }

        $courseId = $input['course_id'] ?? null;
        $stmt = $conn->prepare("INSERT INTO leave_requests (student_id, course_id, from_date, to_date, reason) VALUES (?, ?, ?, ?, ?)");
        $stmt->bind_param("iisss", $input['student_id'], $courseId, $input['from_date'], $input['to_date'], $input['reason']);
        $stmt->execute();
        $leaveId = $conn->insert_id;

        logAudit($conn, $authUser['id'], 'submit_leave', "Leave request submitted ID $leaveId");
        jsonResponse(['success' => true, 'message' => 'Leave request submitted', 'leave_id' => $leaveId]);
        break;

    case 'PUT':
        $input = getJsonInput();
        $id = $input['id'] ?? 0;

        if (empty($id)) {
            jsonResponse(['success' => false, 'message' => 'Leave request ID required'], 400);
        }

        if (empty($input['status']) || !in_array($input['status'], ['approved', 'rejected'])) {
            jsonResponse(['success' => false, 'message' => 'Status must be approved or rejected'], 400);
        }

        $stmt = $conn->prepare("UPDATE leave_requests SET status = ?, remarks = ?, reviewed_by = ? WHERE id = ?");
        $remarks = $input['remarks'] ?? '';
        $stmt->bind_param("ssii", $input['status'], $remarks, $authUser['id'], $id);
        $stmt->execute();

        logAudit($conn, $authUser['id'], 'review_leave', "Leave request ID $id {$input['status']}");
        jsonResponse(['success' => true, 'message' => 'Leave request ' . $input['status']]);
        break;

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>
