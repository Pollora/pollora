<?php

/**
 * Print the tag `pollora:make:theme`, `make:plugin` and `make:module` install by
 * default, without a call to api.github.com: anonymous calls are limited per IP
 * address, which CI runners share. The tags are listed over the git protocol and
 * ordered by the framework's own ModuleDownloader.
 *
 * Usage, from the root of a Pollora site:
 *     php tests/install/latest-template-tag.php <owner/repo>
 *
 * Exits 1, printing nothing on standard output, when the tag the command would
 * have chosen cannot be told. POLLORA_TEMPLATE_GIT_BASE replaces
 * https://github.com/.
 */

declare(strict_types=1);

use Pollora\Modules\Infrastructure\Services\ModuleDownloader;
use Symfony\Component\Process\Process;

require getcwd().'/vendor/autoload.php';

$fail = static function (string $reason): never {
    fwrite(STDERR, "::error::Unable to resolve the template tag: {$reason}\n");
    exit(1);
};

$repository = $argv[1] ?? '';

if ($repository === '') {
    $fail('no repository given (usage: latest-template-tag.php <owner/repo>)');
}

$downloader = new ModuleDownloader($repository);
$base = getenv('POLLORA_TEMPLATE_GIT_BASE') ?: 'https://github.com/';

// Run outside any checkout, so that no credential of a repository configuration is used
$git = new Process(
    ['git', 'ls-remote', '--tags', '--refs', $base.$repository.'.git'],
    sys_get_temp_dir(),
    ['GIT_TERMINAL_PROMPT' => '0'],
    timeout: 60,
);
$git->run();

if (! $git->isSuccessful()) {
    $fail(sprintf('git ls-remote failed for %s: %s', $repository, trim($git->getErrorOutput())));
}

preg_match_all('#\trefs/tags/(.+)$#m', $git->getOutput(), $matches);
$listed = $matches[1];

// The command reads one page of 100 tags from the API, in an order git does not give
if (count($listed) >= 100) {
    $fail(sprintf('%s has %d tags, more than the command reads', $repository, count($listed)));
}

// The names the command keeps are those setVersion() accepts
$names = array_values(array_filter($listed, static function (string $name) use ($downloader): bool {
    try {
        $downloader->setVersion($name);

        return true;
    } catch (InvalidArgumentException) {
        return false;
    }
}));

$tag = $downloader->selectLatestVersion($names);

// Without any version, the command takes the first tag of the API answer: unknown here
if ($tag === null || preg_match('/^v?\d+(\.\d+)*(?:[-+.].*)?$/iD', $tag) !== 1) {
    $fail(sprintf('%s has no tag that is a version', $repository));
}

echo $tag, "\n";
