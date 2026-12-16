<?php

declare(strict_types=1);

/*
 * The framework loads wp-settings.php itself, without wp-config.php. Code that
 * then includes wp-load.php (a plugin serving wp-login.php from another address,
 * for one) makes WordPress require public/wp-config.php a first time, inside the
 * running application: it must have nothing to do.
 */

it('does nothing when WordPress was already loaded by the application', function (): void {
    $root = dirname(__DIR__, 2);
    $script = sprintf(
        'require %s; require_once %s; define("WPINC", "wp-includes"); require %s; echo "left alone";',
        var_export($root.'/vendor/autoload.php', true),
        var_export($root.'/bootstrap/app.php', true),
        var_export($root.'/public/wp-config.php', true),
    );

    exec(escapeshellarg(PHP_BINARY).' -r '.escapeshellarg($script).' 2>&1', $output, $status);

    expect($status)->toBe(0, implode("\n", $output))
        ->and(implode("\n", $output))->toBe('left alone');
});
