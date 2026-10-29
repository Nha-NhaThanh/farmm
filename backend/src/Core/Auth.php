<?php
declare(strict_types=1);
namespace App\Core;

/**
 * Integration point with your existing login module.
 *
 * Assumes login returns an HS256 JWT: {"sub": <user id>, "exp": <unix time>}
 * signed with Config 'jwt_secret'. If your login uses another scheme
 * (sessions, opaque tokens in a table), change ONLY tokenToUserId().
 *
 * The role is always re-read from the database, never trusted from the token,
 * so demoting or deactivating a user takes effect immediately.
 */
final class Auth
{
    private static ?array $user = null;

    public static function user(): array
    {
        if (self::$user !== null) {
            return self::$user;
        }
        $userId = self::tokenToUserId(self::bearerToken());
        $stmt = Database::pdo()->prepare('SELECT id, role, is_active FROM users WHERE id = ?');
        $stmt->execute([$userId]);
        $row = $stmt->fetch();
        if (!$row || !(int) $row['is_active']) {
            Response::error('Unauthenticated', 401);
        }
        return self::$user = ['id' => (int) $row['id'], 'role' => $row['role']];
    }

    public static function id(): int
    {
        return self::user()['id'];
    }

    public static function requireAdmin(): array
    {
        $u = self::user();
        if ($u['role'] !== 'admin') {
            Response::error('Forbidden', 403);
        }
        return $u;
    }

    /** Called by api.php after a successful password check. */
    public static function issueToken(int $userId, int $ttlSeconds = 604800): string
    {
        $h = self::b64(json_encode(['alg' => 'HS256', 'typ' => 'JWT']));
        $p = self::b64(json_encode(['sub' => $userId, 'exp' => time() + $ttlSeconds]));
        $sig = self::b64(hash_hmac('sha256', "$h.$p", (string) Config::get('jwt_secret'), true));
        return "$h.$p.$sig";
    }

    private static function bearerToken(): string
    {
        $h = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
        if (!preg_match('/^Bearer\s+(\S+)$/i', $h, $m)) {
            Response::error('Unauthenticated', 401);
        }
        return $m[1];
    }

    private static function tokenToUserId(string $jwt): int
    {
        $parts = explode('.', $jwt);
        if (count($parts) !== 3) {
            Response::error('Invalid token', 401);
        }
        [$h, $p, $s] = $parts;
        $expected = self::b64(hash_hmac('sha256', "$h.$p", (string) Config::get('jwt_secret'), true));
        if (!hash_equals($expected, $s)) {
            Response::error('Invalid token', 401);
        }
        $payload = json_decode(base64_decode(strtr($p, '-_', '+/')), true);
        if (!is_array($payload) || empty($payload['sub']) || (($payload['exp'] ?? 0) < time())) {
            Response::error('Token expired', 401);
        }
        return (int) $payload['sub'];
    }

    private static function b64(string $bin): string
    {
        return rtrim(strtr(base64_encode($bin), '+/', '-_'), '=');
    }
}