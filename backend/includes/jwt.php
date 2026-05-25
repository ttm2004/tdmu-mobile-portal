<?php
/**
 * JWT Helper — HS256, thuần PHP, không cần library
 * Dùng cho API calls từ Flutter (mobile).
 * Web vẫn dùng session như cũ.
 */

// ── Encode ────────────────────────────────────────────────────

/**
 * Tạo JWT token
 * @param array $payload  Dữ liệu cần mã hóa (không đặt thông tin nhạy cảm)
 * @param int   $ttl      Thời gian sống (giây), 0 = dùng JWT_EXPIRE từ config
 */
function jwtEncode(array $payload, int $ttl = 0): string
{
    $secret = _jwtSecret();
    $now    = time();
    $ttl    = $ttl > 0 ? $ttl : (int)config('jwt.expire', 3600);

    $payload = array_merge($payload, [
        'iat' => $now,
        'exp' => $now + $ttl,
        'jti' => bin2hex(random_bytes(8)), // unique token id
    ]);

    $header  = _jwtBase64(['alg' => 'HS256', 'typ' => 'JWT']);
    $body    = _jwtBase64($payload);
    $sig     = _jwtSign("$header.$body", $secret);

    return "$header.$body.$sig";
}

// ── Decode ────────────────────────────────────────────────────

/**
 * Giải mã và xác thực JWT token
 * @return array|null  Payload nếu hợp lệ, null nếu không hợp lệ / hết hạn
 */
function jwtDecode(string $token): ?array
{
    $parts = explode('.', $token);
    if (count($parts) !== 3) return null;

    [$header, $body, $sig] = $parts;

    // Xác thực chữ ký
    $secret   = _jwtSecret();
    $expected = _jwtSign("$header.$body", $secret);
    if (!hash_equals($expected, $sig)) return null;

    // Decode payload
    $payload = json_decode(_jwtBase64Decode($body), true);
    if (!is_array($payload)) return null;

    // Kiểm tra hết hạn
    if (isset($payload['exp']) && $payload['exp'] < time()) return null;

    return $payload;
}

/**
 * Lấy JWT từ header Authorization: Bearer <token>
 */
function jwtFromRequest(): ?string
{
    $header = $_SERVER['HTTP_AUTHORIZATION'] ?? '';
    if (str_starts_with($header, 'Bearer ')) {
        return trim(substr($header, 7));
    }
    return null;
}

/**
 * Xác thực JWT từ request và set $_SESSION tương ứng
 * Trả về true nếu thành công
 */
function jwtAuthFromRequest(mysqli $conn): bool
{
    $token = jwtFromRequest();
    if (!$token) return false;

    $payload = jwtDecode($token);
    if (!$payload) return false;

    $uid  = (int)($payload['uid'] ?? 0);
    $role = (string)($payload['role'] ?? '');
    if (!$uid || !$role) return false;

    // Kiểm tra user vẫn active trong DB (cache nhẹ theo jti trong session)
    $jti = $payload['jti'] ?? '';
    $cacheKey = '_jwt_valid_' . md5($jti);
    if (!isset($_SESSION[$cacheKey])) {
        $stmt = $conn->prepare("SELECT id, role, status FROM users WHERE id=? AND status=1 LIMIT 1");
        $stmt->bind_param('i', $uid);
        $stmt->execute();
        $user = $stmt->get_result()->fetch_assoc();
        $stmt->close();
        if (!$user) return false;
        $_SESSION[$cacheKey] = true;
    }

    // Set session vars để các handler hiện tại hoạt động bình thường
    $_SESSION['user_id']        = $uid;
    $_SESSION['role']           = $role;
    $_SESSION['full_name']      = $payload['name'] ?? '';
    $_SESSION['username']       = $payload['sub'] ?? '';
    $_SESSION['_last_activity'] = time();
    $_SESSION['_jwt_auth']      = true; // đánh dấu đang dùng JWT

    return true;
}

// ── Internals ─────────────────────────────────────────────────

function _jwtSecret(): string
{
    $secret = config('jwt.secret', '');
    if (empty($secret)) {
        // Fallback: dùng APP_KEY nếu JWT_SECRET chưa set
        $secret = config('app.key', 'fallback_secret_change_me');
    }
    return $secret;
}

function _jwtBase64(array $data): string
{
    return rtrim(strtr(base64_encode(json_encode($data, JSON_UNESCAPED_UNICODE)), '+/', '-_'), '=');
}

function _jwtBase64Decode(string $data): string
{
    return base64_decode(strtr($data, '-_', '+/') . str_repeat('=', 3 - (3 + strlen($data)) % 4));
}

function _jwtSign(string $data, string $secret): string
{
    return rtrim(strtr(base64_encode(hash_hmac('sha256', $data, $secret, true)), '+/', '-_'), '=');
}
