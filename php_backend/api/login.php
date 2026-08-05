<?php
ob_start();
error_reporting(0);
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");
header("Access-Control-Allow-Methods: POST, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    ob_clean();
    http_response_code(200);
    exit();
}

require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/auth_helper.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(['success' => false, 'message' => 'Method not allowed'], 405);
}

$input = getJsonInput();
$email = trim($input['email'] ?? '');
$password = trim($input['password'] ?? '');
$role = trim($input['role'] ?? '');

if (empty($email) || empty($password)) {
    jsonResponse(['success' => false, 'message' => 'Email and password required'], 400);
}

$stmt = $conn->prepare("SELECT id, role, name, email, password_hash FROM users WHERE email = ? AND is_active = 1");
if (!$stmt) {
    jsonResponse(['success' => false, 'message' => 'Database error'], 500);
}
$stmt->bind_param("s", $email);
$stmt->execute();
$result = $stmt->get_result();

if ($result->num_rows === 0) {
    jsonResponse(['success' => false, 'message' => 'Invalid email or password'], 401);
}

$user = $result->fetch_assoc();

if ($user['password_hash'] !== md5($password)) {
    jsonResponse(['success' => false, 'message' => 'Invalid email or password'], 401);
}

if (!empty($role) && $user['role'] !== $role) {
    jsonResponse(['success' => false, 'message' => 'Invalid role for this account'], 403);
}

$token = generateToken($email);
$updateStmt = $conn->prepare("UPDATE users SET token = ? WHERE id = ?");
if (!$updateStmt) {
    jsonResponse(['success' => false, 'message' => 'Database error'], 500);
}
$updateStmt->bind_param("si", $token, $user['id']);
$updateStmt->execute();

jsonResponse([
    'success' => true,
    'token' => $token,
    'user' => [
        'id' => $user['id'],
        'name' => $user['name'],
        'email' => $user['email'],
        'role' => $user['role'],
    ]
]);
?>