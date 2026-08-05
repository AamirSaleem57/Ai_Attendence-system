<?php
ob_start();
error_reporting(0);
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");
header("Access-Control-Allow-Methods: GET, POST, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(200); exit(); }

require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/auth_helper.php';

$authUser = validateToken($conn);
$method = $_SERVER['REQUEST_METHOD'];

switch ($method) {
    case 'GET':
        $limit = intval($_GET['limit'] ?? 100);
        $offset = intval($_GET['offset'] ?? 0);
        $action = $_GET['action'] ?? '';
        $userId = $_GET['user_id'] ?? '';

        $sql = "SELECT al.*, u.name as user_name, u.role as user_role
                FROM audit_logs al
                LEFT JOIN users u ON u.id = al.user_id";

        $conditions = [];
        $params = [];
        $types = '';

        if (!empty($action)) {
            $conditions[] = "al.action LIKE ?";
            $params[] = "%$action%";
            $types .= 's';
        }

        if (!empty($userId)) {
            $conditions[] = "al.user_id = ?";
            $params[] = $userId;
            $types .= 'i';
        }

        if (!empty($conditions)) {
            $sql .= " WHERE " . implode(' AND ', $conditions);
        }

        $sql .= " ORDER BY al.created_at DESC LIMIT ? OFFSET ?";
        $params[] = $limit;
        $params[] = $offset;
        $types .= 'ii';

        $stmt = $conn->prepare($sql);
        $stmt->bind_param($types, ...$params);
        $stmt->execute();
        $result = $stmt->get_result();
        $rows = [];
        while ($row = $result->fetch_assoc()) {
            $rows[] = $row;
        }

        $countSql = "SELECT COUNT(*) as total FROM audit_logs al";
        if (!empty($conditions)) {
            $countSql .= " WHERE " . implode(' AND ', $conditions);
        }
        $countStmt = $conn->prepare($countSql);
        if (!empty($params)) {
            // Re-bind for count query without limit/offset
            $countParams = array_slice($params, 0, count($params) - 2);
            $countTypes = substr($types, 0, -2);
            if (!empty($countParams)) {
                $countStmt->bind_param($countTypes, ...$countParams);
            }
        }
        $countStmt->execute();
        $total = $countStmt->get_result()->fetch_assoc()['total'];

        jsonResponse([
            'success' => true,
            'data' => $rows,
            'total' => $total,
            'limit' => $limit,
            'offset' => $offset
        ]);
        break;

    case 'POST':
        $input = getJsonInput();

        if (empty($input['action'])) {
            jsonResponse(['success' => false, 'message' => 'Action required'], 400);
        }

        logAudit($conn, $authUser['id'], $input['action'], $input['details'] ?? '');
        jsonResponse(['success' => true, 'message' => 'Log entry created']);
        break;

    default:
        jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}
?>
