#!/usr/bin/env bash
#
# Install WordPress on the Pollora site under test. Run from its root, inside
# its container, with the options of pollora:install.
#
# pollora:install generates the theme "default" from the latest tag of
# pollora/theme-default, which it reads from api.github.com; it takes no option
# to give it a version. Anonymous calls to the API are limited per IP address,
# which CI runners share. When, and only when, the list of tags was refused, the
# theme is generated here instead, with the same command and the tag read over
# the git protocol. Any other reason for a missing theme fails.
set -euo pipefail

THEME=default
REPOSITORY=pollora/theme-default

log=$(mktemp)
trap 'rm -f "$log"' EXIT

php artisan pollora:install "$@" 2>&1 | tee "$log"

if [ ! -f "themes/$THEME/style.css" ]; then
    if ! grep -qF "Unable to read the list of tags of $REPOSITORY " "$log"; then
        echo "::error::pollora:install generated no theme, and not because the list of tags was refused" >&2
        exit 1
    fi

    tag=$(php tests/install/latest-template-tag.php "$REPOSITORY")
    echo "::warning::pollora:install could not list the tags of $REPOSITORY: generating the theme from tag $tag"
    php artisan pollora:make:theme "$THEME" --repository="$REPOSITORY" --repo-version="$tag" --activate --no-interaction
fi

active=$(wp theme list --status=active --field=name)

if [ "$active" != "$THEME" ]; then
    echo "::error::the active theme is \"$active\" instead of \"$THEME\"" >&2
    exit 1
fi
