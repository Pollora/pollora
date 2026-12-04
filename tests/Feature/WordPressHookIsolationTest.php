<?php

declare(strict_types=1);

use Pollora\Support\Facades\Action;

// Guards the isolation `Tests\TestCase` gets from `IsolatesWordPressHooks`.
// The whole scenario is one test that builds its applications itself, so it
// holds when run alone, filtered or after any other test.
it('does not leak WordPress hooks from one application to the next', function (): void {
    // The load of WordPress is only recorded in this environment (phpunit.xml).
    expect(app()->environment())->toBe('testing');

    $nextApplication = function (): void {
        $this->tearDown();
        $this->setUp();
    };

    $countCallbacks = fn (): int => array_sum(array_map(
        fn (WP_Hook $hook): int => array_sum(array_map(count(...), $hook->callbacks)),
        $GLOBALS['wp_filter'],
    ));

    $runFooter = function (): void {
        // Otherwise theme.json may come from a cache and its filters not run.
        wp_clean_theme_json_cache();

        ob_start();

        try {
            do_action('wp_footer');
        } finally {
            ob_end_clean();
        }
    };

    $expectThemeViews = function (): void {
        $views = realpath(base_path('themes/'.get_stylesheet().'/resources/views'));

        // A project without a theme in themes/ has no theme views to find.
        if ($views !== false) {
            expect(array_map(realpath(...), view()->getFinder()->getPaths()))->toContain($views);
        }
    };

    add_action('pollora_isolation_probe', '__return_true');
    Action::add('pollora_isolation_probe_facade', '__return_true');

    expect(has_action('pollora_isolation_probe'))->toBeTrue()
        ->and(has_action('pollora_isolation_probe_facade'))->toBeTrue();

    $nextApplication();

    // The first application may be the one that loaded WordPress: callbacks are
    // compared between the two that follow it.
    $callbacks = $countCallbacks();

    expect(has_action('pollora_isolation_probe'))->toBeFalse()
        ->and(has_action('pollora_isolation_probe_facade'))->toBeFalse();

    // A callback left by a flushed application would fail to resolve here.
    $runFooter();
    $expectThemeViews();

    $nextApplication();

    expect($countCallbacks())->toBe($callbacks);

    $runFooter();
    $expectThemeViews();
});
