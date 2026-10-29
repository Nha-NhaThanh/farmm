<?php
declare(strict_types=1);
namespace App\Controllers;

use App\Core\{Auth, Database, Request, Response};

final class ProfileController
{
    private const FIELDS = ['full_name','date_of_birth','gender','phone','address_line','district','province','country'];

    public function show(): void
    {
        // full_name falls back to the one entered at registration (users.full_name)
        $stmt = Database::pdo()->prepare(
            'SELECT u.id AS user_id, u.username, u.role,
                    COALESCE(p.full_name, u.full_name) AS full_name,
                    p.date_of_birth, p.gender, p.phone, p.address_line, p.district, p.province, p.country,
                    TIMESTAMPDIFF(YEAR, p.date_of_birth, CURDATE()) AS age
             FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id WHERE u.id = ?'
        );
        $stmt->execute([Auth::id()]);
        Response::json($stmt->fetch());
    }

    public function update(): void
    {
        $data = Request::pick(Request::body(), self::FIELDS);
        $errors = [];
        if (array_key_exists('full_name', $data) && trim((string) $data['full_name']) === '') {
            $errors['full_name'] = 'Required';
        }
        if (!empty($data['gender']) && !in_array($data['gender'], ['male','female','other'], true)) {
            $errors['gender'] = 'Invalid';
        }
        if (!empty($data['date_of_birth'])) {
            $d = \DateTime::createFromFormat('Y-m-d', $data['date_of_birth']);
            if (!$d || $d->format('Y-m-d') !== $data['date_of_birth'] || $d > new \DateTime()) {
                $errors['date_of_birth'] = 'Invalid date';
            }
        }
        if ($errors) { Response::error('Validation failed', 422, $errors); }
        if (!$data) { Response::error('Nothing to update', 400); }

        $data = array_map(fn($v) => is_string($v) && trim($v) === '' ? null : $v, $data);
        $cols = array_keys($data);
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        $sql = 'INSERT INTO user_profiles (user_id, ' . implode(',', $cols) . ') VALUES (?, '
             . implode(',', array_fill(0, count($cols), '?')) . ') ON DUPLICATE KEY UPDATE '
             . implode(',', array_map(fn($c) => "$c = VALUES($c)", $cols));
        $pdo->prepare($sql)->execute([Auth::id(), ...array_values($data)]);
        if (isset($data['full_name'])) { // keep users.full_name in sync
            $pdo->prepare('UPDATE users SET full_name = ? WHERE id = ?')->execute([trim($data['full_name']), Auth::id()]);
        }
        $pdo->commit();

        $this->show();
    }
}