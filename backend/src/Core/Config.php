<?php
declare(strict_types=1);

namespace App\Core;

class Config
{
    private static ?array $config = null;

    private static function load(): array
    {
        if (self::$config === null) {
            $path = __DIR__ . '/config.php';

            if (!is_file($path)) {
                throw new \RuntimeException(
                    'Config file not found: ' . $path
                );
            }

            self::$config = require $path;
        }

        return self::$config;
    }

    public static function get(string $key, mixed $default = null): mixed
    {
        $config = self::load();

        foreach (explode('.', $key) as $part) {
            if (!is_array($config) || !array_key_exists($part, $config)) {
                return $default;
            }

            $config = $config[$part];
        }

        return $config;
    }
}
