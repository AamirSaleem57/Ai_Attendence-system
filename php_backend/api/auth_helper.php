<?php
error_reporting(0);
require_once __DIR__ . '/../config/db.php';

function validateToken($conn) {
    $token = null;

    // Method 1: getallheaders()
    if (function_exists('getallheaders')) {
        $headers = getallheaders();
        if (is_array($headers)) {
            foreach ($headers as $key => $value) {
                if (strtolower($key) === 'authorization' && strpos($value, 'Bearer ') === 0) {
                    $token = substr($value, 7);
                    break;
                }
            }
        }
    }

    // Method 2: $_SERVER['HTTP_AUTHORIZATION'] set by .htaccess
    if (empty($token) && !empty($_SERVER['HTTP_AUTHORIZATION'])) {
        $auth = $_SERVER['HTTP_AUTHORIZATION'];
        if (strpos($auth, 'Bearer ') === 0) {
            $token = substr($auth, 7);
        }
    }

    // Method 3: REDIRECT_HTTP_AUTHORIZATION
    if (empty($token) && !empty($_SERVER['REDIRECT_HTTP_AUTHORIZATION'])) {
        $auth = $_SERVER['REDIRECT_HTTP_AUTHORIZATION'];
        if (strpos($auth, 'Bearer ') === 0) {
            $token = substr($auth, 7);
        }
    }

    // Method 4: direct $_SERVER['Authorization']
    if (empty($token) && !empty($_SERVER['Authorization'])) {
        $auth = $_SERVER['Authorization'];
        if (strpos($auth, 'Bearer ') === 0) {
            $token = substr($auth, 7);
        }
    }

    // Method 5: apache_request_headers()
    if (empty($token) && function_exists('apache_request_headers')) {
        $headers = apache_request_headers();
        if (is_array($headers)) {
            foreach ($headers as $key => $value) {
                if (strtolower($key) === 'authorization' && strpos($value, 'Bearer ') === 0) {
                    $token = substr($value, 7);
                    break;
                }
            }
        }
    }

    // Method 6: brute-force all $_SERVER keys
    if (empty($token)) {
        foreach ($_SERVER as $key => $value) {
            if (stripos($key, 'AUTHORIZATION') !== false || stripos($key, 'HTTP_AUTHORIZATION') !== false) {
                if (is_string($value) && strpos($value, 'Bearer ') === 0) {
                    $token = substr($value, 7);
                    break;
                }
            }
        }
    }

    if (empty($token)) {
        jsonResponse([
            'success' => false,
            'message' => 'Authentication required. Please login again.'
        ], 401);
    }

    $stmt = $conn->prepare(
        "SELECT id, role, name, email FROM users WHERE token = ? AND is_active = 1"
    );
    if (!$stmt) {
        jsonResponse(['success' => false, 'message' => 'Database error'], 500);
    }
    $stmt->bind_param("s", $token);
    $stmt->execute();
    $result = $stmt->get_result();

    if ($result->num_rows === 0) {
        jsonResponse([
            'success' => false,
            'message' => 'Session expired. Please login again.'
        ], 401);
    }

    return $result->fetch_assoc();
}

function generateToken($email) {
    return md5($email . time() . rand(1000, 9999));
}

function logAudit($conn, $userId, $action, $details = '') {
    if (empty($userId)) return;
    $ip = $_SERVER['REMOTE_ADDR'] ?? '';
    $agent = $_SERVER['HTTP_USER_AGENT'] ?? '';
    $stmt = $conn->prepare(
        "INSERT INTO audit_logs (user_id, action, details, ip_address, user_agent)
         VALUES (?, ?, ?, ?, ?)"
    );
    $stmt->bind_param("issss", $userId, $action, $details, $ip, $agent);
    $stmt->execute();
}
?>