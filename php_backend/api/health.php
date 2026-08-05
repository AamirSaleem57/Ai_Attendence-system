<?php
ob_start();
error_reporting(0);
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");
header("Access-Control-Allow-Methods: GET, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(200); exit(); }

require_once __DIR__ . '/../config/db.php';

$stmt = $conn->query("SELECT COUNT(*) as total FROM users");
$userCount = $stmt->fetch_assoc()['total'];

echo json_encode([
    'status' => 'ok',
    'database' => 'connected',
    'users_count' => intval($userCount),
    'timestamp' => date('Y-m-d H:i:s'),
]);
?>
