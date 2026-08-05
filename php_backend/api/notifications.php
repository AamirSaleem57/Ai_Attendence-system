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
        $receiverId = $_GET['user_id'] ?? $authUser['id'];
        $unreadOnly = $_GET['unread'] ?? '';

        $sql = "SELECT n.*, u.name as sender_name
                FROM notifications n
                LEFT JOIN users u ON u.id = n.sender_id
                WHERE (n.receiver_type = 'all'
                       OR (n.receiver_type = 'specific' AND n.receiver_id = ?)
                       OR (n.receiver_type = ? AND ? = 'all'))";

        $params = [$receiverId, $authUser['role'], $authUser['role']];
        $types = 'iss';

        if ($unreadOnly === '1') {
            $sql .= " AND n.is_read = 0";
        }

        $sql .= " ORDER BY n.created_at DESC LIMIT 50";

        $stmt = $conn->prepare($sql);
        $stmt->bind_param($types, ...$params);
        $stmt->execute();
        $result = $stmt->get_result();
        $rows = [];
        while ($row = $result->fetch_assoc()) {
            $rows[] = $row;
        }

        $countStmt = $conn->prepare("SELECT COUNT(*) as unread_count FROM notifications n WHERE (n.receiver_type = 'all' OR (n.receiver_type = 'specific' AND n.receiver_id = ?) OR (n.receiver_type = ? AND ? = 'all')) AND n.is_read = 0");
        $countStmt->bind_param("iss", $receiverId, $authUser['role'], $authUser['role']);
        $countStmt->execute();
        $countResult = $countStmt->get_result()->fetch_assoc();

        jsonResponse([
            'success' => true,
            'data' => $rows,
            'unread_count' => $countResult['unread_count'] ?? 0
        ]);
        break;

    case 'POST':
        $input = getJsonInput();

        if (empty($input['title']) || empty($input['message'])) {
            jsonResponse(['success' => false, 'message' => 'Title and message required'], 400);
        }

        $receiverType = $input['receiver_type'] ?? 'all';
        $receiverId = $input['receiver_id'] ?? null;

        $stmt = $conn->prepare("INSERT INTO notifications (sender_id, receiver_type, receiver_id, title, message) VALUES (?, ?, ?, ?, ?)");
        $stmt->bind_param("isiss", $authUser['id'], $receiverType, $receiverId, $input['title'], $input['message']);
        $stmt->execute();
        $notifId = $conn->insert_id;

        logAudit($conn, $authUser['id'], 'send_notification', "Sent notification: {$input['title']} to $receiverType");
        jsonResponse(['success' => true, 'message' => 'Notification sent', 'notification_id' => $notifId]);
        break;

    case 'PUT':
        $input = getJsonInput();
        $id = $input['id'] ?? 0;

        if (empty($id)) {
            $stmt = $conn->prepare("UPDATE notifications SET is_read = 1 WHERE (receiver_type = 'all' OR receiver_id = ?) AND is_read = 0");
            $stmt->bind_param("i", $authUser['id']);
            $stmt->execute();
            jsonResponse(['success' => true, 'message' => 'All notifications marked as read']);
        } else {
            $stmt = $conn->prepare("UPDATE notifications SET is_read = 1 WHERE id = ?");
            $stmt->bind_param("i", $id);
            $stmt->execute();
            jsonResponse(['success' => true, 'message' => 'Notification marked as read']);
        }
        break;

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>
