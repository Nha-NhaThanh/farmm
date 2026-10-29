<?php
declare(strict_types=1);

spl_autoload_register(function (string $class) {
    $path = __DIR__ . '/../src/' . str_replace(['App\\', '\\'], ['', '/'], $class) . '.php';
    if (is_file($path)) {
        require_once $path;
    }
});

use App\Controllers\{ProfileController, LandController, LogController};
use App\Core\{Config, Response, Router};

// CORS (needed for the web admin panel and Flutter web)
$origins = Config::get('cors_origins');
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';
if (in_array('*', $origins, true) || in_array($origin, $origins, true)) {
    header('Access-Control-Allow-Origin: ' . ($origin ?: '*'));
    header('Access-Control-Allow-Headers: Authorization, Content-Type');
    header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
}
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }

set_exception_handler(function (Throwable $e) {
    error_log((string) $e);               // details go to the server log only
    Response::error('Internal server error', 500);
});

$profile = new ProfileController();
$lands   = new LandController();
$logs    = new LogController();

$r = new Router();
$r->add('GET',    '/v1/profile',            [$profile, 'show']);
$r->add('PUT',    '/v1/profile',            [$profile, 'update']);

$r->add('GET',    '/v1/lands',              [$lands, 'index']);
$r->add('POST',   '/v1/lands',              [$lands, 'store']);
$r->add('GET',    '/v1/lands/{id}',         [$lands, 'show']);
$r->add('PUT',    '/v1/lands/{id}',         [$lands, 'update']);
$r->add('DELETE', '/v1/lands/{id}',         [$lands, 'destroy']);

$r->add('GET',    '/v1/log-types',          [$logs, 'types']);
$r->add('GET',    '/v1/lands/{id}/logs',    [$logs, 'index']);
$r->add('POST',   '/v1/lands/{id}/logs',    [$logs, 'store']);
$r->add('GET',    '/v1/logs/{id}',          [$logs, 'show']);
$r->add('PUT',    '/v1/logs/{id}',          [$logs, 'update']);
$r->add('DELETE', '/v1/logs/{id}',          [$logs, 'destroy']);

// Works from any folder / server: route everything from "/v1/" onward.
$uriPath = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
$pos = strpos($uriPath, '/v1/');
$path = $pos !== false ? rtrim(substr($uriPath, $pos), '/') : $uriPath;
$r->dispatch($_SERVER['REQUEST_METHOD'], $path);