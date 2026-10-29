<?php
// Your original auth endpoint, with two changes:
//  1) DB settings + secret come from ../config.php (single source of truth)
//  2) login now returns a signed token and the user's role.
header('Content-Type: application/json; charset=utf-8');


require_once __DIR__ . '/Config.php';
require_once __DIR__ . '/Auth.php';

use App\Core\Auth;
use App\Core\Config;

try {
    $c = Config::get('db');
    $pdo = new PDO(
        "mysql:host={$c['host']};port={$c['port']};dbname={$c['name']};charset=utf8mb4",
        $c['user'],
        $c['pass'],
        [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        ]
    );

    $data = json_decode(file_get_contents('php://input'), true);

    if (!is_array($data)) {
        throw new Exception('Dữ liệu gửi lên không hợp lệ');
    }

    $action = $data['action'] ?? '';
    $username = trim($data['username'] ?? '');
    $password = $data['password'] ?? '';

    if ($username === '' || $password === '') {
        throw new Exception('Vui lòng nhập username và mật khẩu');
    }

    if (strlen($username) > 50 || strlen($password) > 72) {
        throw new Exception('Thông tin nhập quá dài');
    }

    if ($action === 'register') {
        $fullName = trim($data['full_name'] ?? '');

        if ($fullName === '') {
            throw new Exception('Vui lòng nhập họ và tên');
        }

        if (!preg_match('/^[a-zA-Z0-9_]{3,50}$/', $username)) {
            throw new Exception(
                'Username cần từ 3-50 ký tự, gồm chữ không dấu, số hoặc _'
            );
        }

        if (strlen($password) < 8) {
            throw new Exception('Mật khẩu cần ít nhất 8 ký tự');
        }

        $hash = password_hash($password, PASSWORD_DEFAULT);

        $stmt = $pdo->prepare(
            'INSERT INTO users (username, full_name, password_hash)
             VALUES (?, ?, ?)'
        );
        $stmt->execute([$username, $fullName, $hash]);

        echo json_encode([
            'success' => true,
            'message' => 'Đăng ký thành công'
        ]);
        exit;
    }

    if ($action === 'login') {
        $stmt = $pdo->prepare(
            'SELECT id, username, full_name, password_hash, role, is_active
             FROM users WHERE username = ? LIMIT 1'
        );
        $stmt->execute([$username]);
        $account = $stmt->fetch();

        if (
            !$account ||
            !(int) $account['is_active'] ||
            !password_verify($password, $account['password_hash'])
        ) {
            http_response_code(401);
            echo json_encode([
                'success' => false,
                'message' => 'Username hoặc mật khẩu không đúng'
            ]);
            exit;
        }

        echo json_encode([
            'success' => true,
            'message' => 'Đăng nhập thành công',
            'token' => Auth::issueToken((int) $account['id']),
            'user' => [
                'id' => (int) $account['id'],
                'username' => $account['username'],
                'full_name' => $account['full_name'],
                'role' => $account['role'],
            ]
        ]);
        exit;
    }

    http_response_code(400);
    echo json_encode([
        'success' => false,
        'message' => 'Action không hợp lệ'
    ]);
} catch (PDOException $e) {
    if ($e->getCode() === '23000') {
        http_response_code(409);
        echo json_encode([
            'success' => false,
            'message' => 'Username đã tồn tại'
        ]);
    } else {
        error_log($e->getMessage());
        http_response_code(500);
        echo json_encode([
            'success' => false,
            'message' => 'Không thể kết nối hoặc truy vấn MySQL'
        ]);
    }
} catch (Throwable $e) {
    http_response_code(400);
    echo json_encode([
        'success' => false,
        'message' => $e->getMessage()
    ]);
}