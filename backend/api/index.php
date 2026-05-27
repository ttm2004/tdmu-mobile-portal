<?php
/**
 * API Router — backend/api/index.php
 *
 * URL pattern: /backend/api/{module}/{action}
 * Method: GET | POST | PUT | DELETE
 * Auth: session-based (same session as web)
 * Response: JSON
 *
 * Usage:
 *   GET  /api/auth/me
 *   POST /api/auth/login
 *   GET  /api/semesters
 *   GET  /api/course-sections?semester_id=1
 *   POST /api/grades
 *   ...
 */

require_once '../config/database.php';
require_once '../includes/auth.php';
require_once '../includes/jwt.php';

// ── CORS (cho dev, restrict trên production) ──────────────────
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';
$allowedOrigins = [
    'http://localhost:3000',   // React dev
    'http://localhost:8080',   // Vue dev
    'http://localhost',
    'http://127.0.0.1',
    'http://127.0.0.1:3000',
    'http://127.0.0.1:8080',
];
// Chỉ dùng exact match — tránh bypass bằng subdomain như evil-localhost.com
if (in_array($origin, $allowedOrigins, true)) {
    header("Access-Control-Allow-Origin: $origin");
    header('Access-Control-Allow-Credentials: true');
}
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, X-CSRF-Token, X-Requested-With');
header('Content-Type: application/json; charset=utf-8');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit();
}

// ── Parse route ───────────────────────────────────────────────
$uri    = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
$apiPos = strpos($uri, '/api/');
$path   = $apiPos === false ? '' : substr($uri, $apiPos + strlen('/api/'));
$path   = ltrim($path, '/');
$parts  = explode('/', $path);
$module = $parts[0] ?? '';
$method = $_SERVER['REQUEST_METHOD'];

// Support both patterns:
//   /module/action              → $id=null, $action=$parts[1]
//   /module/{id}/action         → $id=$parts[1] (numeric or 'me'), $action=$parts[2]
//   /module/{id}/action/{subId} → same + $parts[3]
$idRaw = $parts[1] ?? '';
// 'me' chỉ là id đặc biệt khi có action sau nó: /students/me/register/...
// Nếu không có parts[2] thì 'me' là action: /students/me
if ($idRaw !== '' && (is_numeric($idRaw) || ($idRaw === 'me' && isset($parts[2]) && $parts[2] !== ''))) {
    $id     = is_numeric($idRaw) ? (int)$idRaw : $idRaw;
    $action = $parts[2] ?? '';
} else {
    $id     = isset($parts[2]) && is_numeric($parts[2]) ? (int)$parts[2] : null;
    $action = $parts[1] ?? '';
}

// ── Parse JSON body ───────────────────────────────────────────
$body = [];
if (in_array($method, ['POST','PUT','PATCH'])) {
    $raw = file_get_contents('php://input');
    if ($raw) {
        $body = json_decode($raw, true) ?? [];
    }
    // Fallback to $_POST
    if (empty($body)) $body = $_POST;
}

// ── Response helpers ──────────────────────────────────────────
function apiOk(mixed $data = null, string $message = 'OK', int $code = 200): never
{
    http_response_code($code);
    echo json_encode([
        'success' => true,
        'message' => $message,
        'data'    => $data,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit();
}

function apiError(string $message, int $code = 400, mixed $errors = null): never
{
    http_response_code($code);
    echo json_encode([
        'success' => false,
        'message' => $message,
        'errors'  => $errors,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit();
}

function requireApiAuth(): void
{
    if (!isLoggedIn()) {
        apiError('Chưa đăng nhập', 401);
    }
}

function requireApiRole(array $roles): void
{
    requireApiAuth();
    $userRole = $_SESSION['role'] ?? '';
    if ($userRole === 'admin') return;
    if (!in_array($userRole, $roles)) {
        // Kiểm tra RBAC roles
        foreach ($roles as $role) {
            if (function_exists('hasRole') && hasRole($role)) return;
        }
        apiError('Không có quyền truy cập', 403);
    }
}

// ── JWT auth (cho Flutter/mobile) ────────────────────────────
// Nếu request có Authorization: Bearer <token>, xác thực JWT
// và set session vars để các handler hoạt động bình thường.
// Web không gửi header này nên không bị ảnh hưởng.
if (isset($_SERVER['HTTP_AUTHORIZATION']) && str_starts_with($_SERVER['HTTP_AUTHORIZATION'], 'Bearer ')) {
    jwtAuthFromRequest($conn);
}

// ── Route to handler ──────────────────────────────────────────
$handlerFile = __DIR__ . "/handlers/{$module}.php";

if (!$module) {
    apiOk(['version' => '1.0', 'modules' => [
        'auth', 'semesters', 'subjects', 'course-sections',
        'grades', 'students', 'teachers', 'exam-schedules',
        'proposals', 'notifications', 'reports',
    ]], 'TDMU API v1.0');
}

if (!file_exists($handlerFile)) {
    apiError("Module '$module' không tồn tại", 404);
}

// Pass context to handler
$ctx = compact('conn', 'method', 'action', 'id', 'body');
require $handlerFile;

apiError('Endpoint không tồn tại', 404);
