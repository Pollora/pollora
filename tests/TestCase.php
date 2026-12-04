<?php

declare(strict_types=1);

namespace Tests;

use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Pollora\Testing\IsolatesWordPressHooks;

abstract class TestCase extends BaseTestCase
{
    // WordPress is loaded once per test process, an application is built for
    // each test: without this, the hooks of one test reach the next ones.
    use IsolatesWordPressHooks;
}
