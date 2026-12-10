#!/usr/bin/env bash
# Tests of bump-framework.sh against a local copy of Packagist and a stand-in
# for composer, which writes the lock the test prepared.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/p2/pollora" "$dir/bin" "$dir/project"
failures=0

echo '{"packages":{"pollora/framework":[{"version":"v14.0.0"},{"version":"v13.10.0"},{"version":"v13.9.0"},{"version":"v13.11.0-RC1"}]}}' > "$dir/p2/pollora/framework.json"

cat > "$dir/bin/composer" <<'FAKE'
#!/usr/bin/env bash
echo "composer $*"
[ -f "$FAKE_DIR/next.lock" ] && cp "$FAKE_DIR/next.lock" composer.lock
exit "${FAKE_STATUS:-0}"
FAKE
chmod +x "$dir/bin/composer"

lock() { # file framework roles [patch]
    jq -n --arg f "$2" --arg r "$3" --arg patch "${4:-}" '{packages: [
        {name: "pollora/framework", version: $f},
        ({name: "pollora/roles", version: $r}
            + (if $patch == "" then {} else {extra: {patches: {"a/b": {fix: $patch}}}} end))
        ], "packages-dev": []}' > "$1"
}

project() { # framework roles
    rm -f "$dir/next.lock"
    lock "$dir/project/composer.lock" "$1" "$2"
    printf '# Changelog\n\n## [Unreleased](x)\n\n## [v13.9.0](x) - 2026-01-01\n' > "$dir/project/CHANGELOG.md"
}

run() {
    out=$(cd "$dir/project" && PATH="$dir/bin:$PATH" FAKE_DIR="$dir" LOG="$dir/composer.log" \
        BUMP_DATE=2026-12-01 PACKAGIST_URL="${PACKAGIST:-file://$dir/p2}" \
        bash "$here/../bump-framework.sh" 2>"$dir/stderr")
    rc=$?
}

check() { # name command…
    local name=$1
    shift
    if "$@"; then
        echo "ok   $name"
    else
        echo "FAIL $name (exit $rc)"
        echo "$out"
        cat "$dir/stderr"
        failures=$((failures + 1))
    fi
}

line() { grep -qxF -- "$1" <<<"$out"; }
changelog() { grep -qF -- "$1" "$dir/project/CHANGELOG.md"; }

project v13.10.0 v0.1.0
run
check "the latest release of the major changes nothing" line "changed=false"
check "and composer is not asked" test ! -s "$dir/stderr"

project v13.9.0 v0.1.0
lock "$dir/next.lock" v13.10.0 v0.2.0
run
check "a newer release moves the lock" line "changed=true"
check "and is the one asked for" grep -qF -- "--with pollora/framework:13.10.0" "$dir/composer.log"
check "the packages that moved with it are named" line 'also=`pollora/roles` v0.1.0 → v0.2.0'
check "in the changelog too" changelog 'The lock also moves `pollora/roles` v0.1.0 → v0.2.0'
check "no patch, no change of patches" line "patches_changed=false"

project v13.9.0 v0.1.0
lock "$dir/next.lock" v13.10.0 v0.1.0
run
check "the framework alone moved" line "changed=true"
check "and nothing else is named" line "also="
check "nor in the changelog" bash -c '! grep -qF "also moves" "$0"' "$dir/project/CHANGELOG.md"

project v13.9.0 v0.1.0
lock "$dir/next.lock" v13.10.0 v0.2.0 patches/fix.patch
run
check "a patch of a package that moved is seen" line "patches_changed=true"

project v13.9.0 v0.1.0
FAKE_STATUS=2 run
check "a release the lock cannot take is reported" line "stuck=true"
check "with its version" line "latest=v13.10.0"

project v13.9.0 v0.1.0
FAKE_STATUS=100 run
check "any other composer failure fails" test "$rc" = 100

project v13.9.0 v0.1.0
run
check "a lock that stayed behind fails" test "$rc" = 1

project v13.9.0 v0.1.0
PACKAGIST="file://$dir/missing" run
check "an unreachable Packagist fails" test "$rc" != 0

[ "$failures" = 0 ] || exit 1
