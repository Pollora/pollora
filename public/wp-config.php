<?php

declare(strict_types=1);

// wp-config file to make the WordPress backend aware of our presence

// The framework loads WordPress without this file. When code running in the
// application then includes wp-load.php, WordPress requires it for the first
// time: everything is loaded already, and booting again would fail.
if (defined('WPINC')) {
    return;
}

/*
|--------------------------------------------------------------------------
| Register The Auto Loader
|--------------------------------------------------------------------------
|
| Composer provides a convenient, automatically generated class loader for
| our application. We just need to utilize it! We'll simply require it
| into the script here so that we don't have to worry about manual
| loading any of our classes later on. It feels nice to relax.
|
*/

use Illuminate\Contracts\Http\Kernel;
use Illuminate\Foundation\Bootstrap\BootProviders;
use Illuminate\Foundation\Bootstrap\HandleExceptions;
use Illuminate\Foundation\Bootstrap\LoadConfiguration;
use Illuminate\Foundation\Bootstrap\LoadEnvironmentVariables;
use Illuminate\Foundation\Bootstrap\RegisterFacades;
use Illuminate\Foundation\Bootstrap\RegisterProviders;
use Illuminate\Foundation\Bootstrap\SetRequestForConsole;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Facade;

require_once __DIR__.'/../vendor/autoload.php';

/*
|--------------------------------------------------------------------------
| Turn On The Lights
|--------------------------------------------------------------------------
|
| We need to illuminate PHP development, so let us turn on the lights.
| This bootstraps the framework and gets it ready for use, then it
| will load up this application so that we can run it and send
| the responses back to the browser and delight our users.
|
*/

$app = require_once __DIR__.'/../bootstrap/app.php';

/*
|--------------------------------------------------------------------------
| Run The Application
|--------------------------------------------------------------------------
|
| Once we have the application, we can handle the incoming request
| through the kernel, and send the associated response back to
| the client's browser allowing them to enjoy the creative
| and wonderful application we have prepared for them.
|
*/

$kernel = $app->make(Kernel::class);

$app->bootstrapWith([
    LoadEnvironmentVariables::class,
    LoadConfiguration::class,
    HandleExceptions::class,
    RegisterFacades::class,
    SetRequestForConsole::class,
]);

$app->instance('request', Request::capture());

Facade::clearResolvedInstance('request');

// force the root url to whatever is set in the env file, stops WordPress taking over the root url
// when loading from wp-config.php
url()->useOrigin(config('app.url'));

/* ---------------------------------------------------- */
// Database prefix (WordPress)
/* ---------------------------------------------------- */
// The prefix of the default connection: MySQL, or SQLite when DB_CONNECTION=sqlite.
$table_prefix = config('database.connections.'.config('database.default').'.prefix', 'wp_');

$app->bootstrapWith([
    RegisterProviders::class,
    BootProviders::class,
]);

/* Fake require in order to make WP cli works !
require_once ABSPATH . 'wp-settings.php';
*/
