<?php

declare(strict_types=1);

return [
    /*
    |--------------------------------------------------------------------------
    | Nonce check by default
    |--------------------------------------------------------------------------
    |
    | An AJAX action that declares neither `nonce:` / `->requireNonce()` nor
    | `nonce: false` / `->withoutNonce()` refuses a request without a valid
    | nonce for its action name, guests included. Send it in `_ajax_nonce`
    | (`wp_create_nonce('action_name')`), or declare `nonce: false` where none
    | makes sense.
    |
    */
    'nonce_by_default' => true,
];
