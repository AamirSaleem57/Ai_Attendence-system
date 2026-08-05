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
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $courseId = $_GET['course_id'] ?? '';
        $date = $_GET['date'] ?? date('Y-m-d');
        $studentId = $_GET['student_id'] ?? '';

        if (!empty($courseId) && !empty($date)) {
            $sql = "SELECT u.name as student_name, s.student_code, s.id as student_id,
                           s.department, s.year, s.face_photo,
                           a.id as attendance_id, a.course_id, a.status, a.time_in, a.method, a.remarks,
                           a.date
                    FROM enrollments e
                    JOIN students s ON s.id = e.student_id
                    JOIN users u ON u.id = s.user_id
                    LEFT JOIN attendance a ON a.student_id = s.id AND a.course_id = e.course_id AND a.date = ?
                    WHERE e.course_id = ?
                    ORDER BY u.name ASC";

            $stmt = $conn->prepare($sql);
            $stmt->bind_param("si", $date, $courseId);
        } elseif (!empty($studentId)) {
            $sql = "SELECT a.*, c.name as course_name, c.code as course_code,
                           u.name as marked_by_name
                    FROM attendance a
                    JOIN courses c ON c.id = a.course_id
                    LEFT JOIN users u ON u.id = a.marked_by
                    WHERE a.student_id = ?
                    ORDER BY a.date DESC
                    LIMIT 100";

            $stmt = $conn->prepare($sql);
            $stmt->bind_param("i", $studentId);
        } else {
            $date = $_GET['date'] ?? date('Y-m-d');
            $sql = "SELECT a.*, u.name as student_name, s.student_code,
                           c.name as course_name, c.code as course_code
                    FROM attendance a
                    JOIN students s ON s.id = a.student_id
                    JOIN users u ON u.id = s.user_id
                    JOIN courses c ON c.id = a.course_id
                    WHERE a.date = ?
                    ORDER BY a.time_in DESC";

            $stmt = $conn->prepare($sql);
            $stmt->bind_param("s", $date);
        }

        $stmt->execute();
        $result = $stmt->get_result();
        $rows = [];
        while ($row = $result->fetch_assoc()) {
            $rows[] = $row;
        }
        jsonResponse(['success' => true, 'data' => $rows, 'date' => $date]);
        break;

    case 'POST':
        $input = getJsonInput();
        $records = $input['records'] ?? [];
        $courseId = $input['course_id'] ?? 0;
        $date = $input['date'] ?? date('Y-m-d');
        $methodType = $input['method'] ?? 'manual';

        if (empty($records) || empty($courseId)) {
            jsonResponse(['success' => false, 'message' => 'Records array and course_id required'], 400);
        }

        $conn->begin_transaction();
        try {
            $inserted = 0;
            $stmt = $conn->prepare(
                "INSERT INTO attendance (student_id, course_id, date, time_in, status, marked_by, method)
                 VALUES (?, ?, ?, NOW(), ?, ?, ?)
                 ON DUPLICATE KEY UPDATE status = VALUES(status), time_in = NOW(),
                     method = VALUES(method), marked_by = VALUES(marked_by)"
            );

            foreach ($records as $record) {
                $studentId = $record['student_id'] ?? 0;
                $status = $record['status'] ?? 'absent';
                if ($studentId > 0) {
                    $stmt->bind_param("iissss", $studentId, $courseId, $date, $status, $authUser['id'], $methodType);
                    $stmt->execute();
                    $inserted++;
                }
            }

            $conn->commit();
            logAudit($conn, $authUser['id'], 'mark_attendance', "Marked $inserted records for course $courseId on $date");
            jsonResponse(['success' => true, 'message' => "$inserted attendance records saved"]);
        } catch (Exception $e) {
            $conn->rollback();
            jsonResponse(['success' => false, 'message' => 'Database error: ' . $e->getMessage()], 500);
        }
        break;

    case 'PUT':
        $input = getJsonInput();
        $id = $input['id'] ?? 0;

        // If no id provided, try upsert by student_id + course_id + date
        if (empty($id)) {
            $studentId = $input['student_id'] ?? 0;
            $courseId = $input['course_id'] ?? 0;
            $date = $input['date'] ?? date('Y-m-d');
            $status = $input['status'] ?? 'present';

            if (empty($studentId) || empty($courseId)) {
                jsonResponse(['success' => false, 'message' => 'Attendance ID or (student_id + course_id) required'], 400);
            }

            $stmt = $conn->prepare(
                "INSERT INTO attendance (student_id, course_id, date, status, marked_by, method, time_in)
                 VALUES (?, ?, ?, ?, ?, 'manual', NOW())
                 ON DUPLICATE KEY UPDATE status = VALUES(status), marked_by = VALUES(marked_by), time_in = NOW()"
            );
            $stmt->bind_param("iissi", $studentId, $courseId, $date, $status, $authUser['id']);
            $stmt->execute();

            logAudit($conn, $authUser['id'], 'edit_attendance', "Upsert attendance student=$studentId course=$courseId date=$date");
            jsonResponse(['success' => true, 'message' => 'Attendance record saved']);
        }

        // Update existing by id
        $fields = [];
        $params = [];
        $types = '';

        if (!empty($input['status'])) { $fields[] = "status = ?"; $params[] = $input['status']; $types .= 's'; }
        if (isset($input['remarks'])) { $fields[] = "remarks = ?"; $params[] = $input['remarks']; $types .= 's'; }

        if (empty($fields)) {
            jsonResponse(['success' => false, 'message' => 'No fields to update'], 400);
        }

        $params[] = $id;
        $types .= 'i';
        $stmt = $conn->prepare("UPDATE attendance SET " . implode(', ', $fields) . " WHERE id = ?");
        $stmt->bind_param($types, ...$params);
        $stmt->execute();

        jsonResponse(['success' => true, 'message' => 'Attendance record updated']);
        break;

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>
