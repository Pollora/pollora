#!/usr/bin/env bash
#
# Moves pollora/framework in composer.lock to its latest stable release of the
# locked major, with the packages that release needs, and records it in
# CHANGELOG.md. Changes the working tree only; the workflow commits, pushes and
# opens the pull request.
#
# Prints, one per line, for $GITHUB_OUTPUT:
#   changed=false                                    the lock is up to date
#   changed=true, old=…, new=…, also=…, patches_changed=…    the lock moved
#   changed=false, stuck=true, latest=…              a release is out and the
#       lock cannot take it; composer's explanation is in $LOG
#
# Why the lock: `composer create-project` installs what the tag's lock pins,
# whatever composer.json allows, so a framework tag reaches new projects only
# once a skeleton tag carries it in its lock.

set -euo pipefail

package=pollora/framework
packagist_url=${PACKAGIST_URL:-https://repo.packagist.org/p2}
log=${LOG:-${RUNNER_TEMP:-/tmp}/bump-framework.log}

locked_version() {
    jq -r --arg p "$package" '.packages[] | select(.name == $p) | .version' composer.lock
}

# The patches every locked package declares, not the framework's alone: others
# can move with it.
locked_patches() {
    jq -cS '[(.packages + ."packages-dev")[] | select(.extra.patches) | {name, patches: .extra.patches}] | sort_by(.name)' composer.lock
}

locked_packages() {
    jq -r '(.packages + ."packages-dev")[] | "\(.name) \(.version)"' composer.lock | LC_ALL=C sort
}

old=$(locked_version)
old_patches=$(locked_patches)
old_packages=$(locked_packages)

# What Packagist says is out, not what composer manages to resolve: asked for
# "the newest", composer answers with the locked version when the next one does
# not fit, and the release goes unnoticed.
releases=$(curl -fsSL --retry 3 --max-time 30 "$packagist_url/$package.json")
major=${old#v}
major=${major%%.*}
latest=$(jq -r --arg p "$package" '.packages[$p][].version' <<<"$releases" \
    | sed 's/^v//' | grep -E "^${major}\.[0-9]+\.[0-9]+$" | sort -V | tail -n 1)

if [ "${old#v}" = "$latest" ]; then
    echo "changed=false"
    exit 0
fi

# --no-install: the lock alone changes. The Pollora packages move to their
# latest releases with the framework; any other package moves only when the
# release cannot do without it (--minimal-changes). Extensions alone are
# ignored: the PHP version of config.platform must still hold.
status=0
composer update "$package" 'pollora/*' --with "$package:$latest" \
    --with-all-dependencies --minimal-changes \
    --no-install --no-scripts --no-interaction --no-progress \
    --ignore-platform-req='ext-*' >"$log" 2>&1 || status=$?
cat "$log" >&2

# 2 is composer's "these requirements cannot be resolved". Anything else is a
# failure of the run itself.
if [ "$status" = 2 ]; then
    echo "changed=false"
    echo "stuck=true"
    echo "latest=v$latest"
    exit 0
fi
[ "$status" = 0 ] || exit "$status"

new=$(locked_version)
if [ "${new#v}" != "$latest" ]; then
    echo "::error::composer locked $package $new, expected $latest" >&2
    exit 1
fi

# "name old new" for every other package that moved, came in or left.
moved=$(LC_ALL=C join -a1 -a2 -e none -o 0,1.2,2.2 <(echo "$old_packages") <(locked_packages) \
    | awk -v framework="$package" '$1 != framework && $2 != $3')
also=
if [ -n "$moved" ]; then
    also=$(awk '{printf "%s`%s` %s → %s", (NR > 1 ? ", " : ""), $1, $2, $3}' <<<"$moved")
fi

if [ "$old_patches" = "$(locked_patches)" ]; then
    patches_changed=false
else
    patches_changed=true
fi

OLD="$old" NEW="$new" ALSO="$also" DATE="${BUMP_DATE:-$(date -u +%F)}" python3 - <<'PY'
import os
import re

old, new, date = os.environ["OLD"], os.environ["NEW"], os.environ["DATE"]
repo = "https://github.com/Pollora/pollora"

with open("CHANGELOG.md") as handle:
    text = handle.read()

unreleased = re.search(r"^## \[Unreleased\]\([^)]*\)\n", text, re.M)
if unreleased is None:
    raise SystemExit("CHANGELOG.md has no [Unreleased] section")

next_section = re.search(r"^## \[", text[unreleased.end():], re.M)
body_end = unreleased.end() + (next_section.start() if next_section else len(text) - unreleased.end())
pending = text[unreleased.end():body_end].strip("\n")

bullet = (
    f"- A new project installs `pollora/framework` **{new}**, which the lock now pins "
    f"(it pinned {old}). What changed is in the "
    f"[framework's release notes](https://github.com/Pollora/framework/releases/tag/{new})"
)

if os.environ["ALSO"]:
    bullet += f"\n- The lock also moves {os.environ['ALSO']}"

if "### Changed" in pending:
    head, _, tail = pending.partition("### Changed")
    following = re.search(r"^### ", tail, re.M)
    if following:
        cut = following.start()
        section = tail[:cut].rstrip("\n") + "\n" + bullet + "\n\n" + tail[cut:]
    else:
        section = tail.rstrip("\n") + "\n" + bullet
    pending = head + "### Changed" + section
else:
    pending = (pending + "\n\n" if pending else "") + "### Changed\n" + bullet

heading = f"## [Unreleased]({repo}/compare/{new}...main)\n\n"
release = f"## [{new}]({repo}/compare/{old}...{new}) - {date}\n\n{pending.rstrip(chr(10))}\n\n"

with open("CHANGELOG.md", "w") as handle:
    handle.write(text[:unreleased.start()] + heading + release + text[body_end:].lstrip("\n"))
PY

echo "changed=true"
echo "old=$old"
echo "new=$new"
echo "also=$also"
echo "patches_changed=$patches_changed"
