<?php

declare(strict_types=1);

/*
|--------------------------------------------------------------------------
| Laravel Boost
|--------------------------------------------------------------------------
|
| Only what differs from Boost's defaults. CLAUDE.md imports AGENTS.md, so
| `boost:install` writes the guidelines of Claude Code into AGENTS.md, where
| the other agents write theirs: one block, not one in each file.
|
*/

return [
    'agents' => [
        'claude_code' => [
            'guidelines_path' => 'AGENTS.md',
        ],
    ],
];
