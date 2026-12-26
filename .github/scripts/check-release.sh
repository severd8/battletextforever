#!/usr/bin/env bash
# Checks a release asked for with the Release button, before anything is tagged or uploaded.
# Usage: check-release.sh <version> <commit> [main-commit]   (run from the repository, with all tags fetched)
# main-commit: main when the button was pressed (default: origin/main).
# Prints the full commit hash to release on success; prints why and exits 1 otherwise.
set -euo pipefail

version="$(echo "${1:-}" | tr -d '[:space:]')"
commit="$(echo "${2:-}" | tr -d '[:space:]')"
fail() { echo "::error::$1" >&2; exit 1; }

# vX.Y.Z, or vX.Y.Z-beta1 / vX.Y.Z-alpha1 (those upload to CurseForge as Beta / Alpha).
[[ $version =~ ^v([0-9]+\.[0-9]+\.[0-9]+)(-(beta|alpha)[0-9]+)?$ ]] \
  || fail "\"$version\" isn't a version. Type it like v1.70.0 (a small v, no dot after it), or v1.70.0-beta1 for a beta."
base="${BASH_REMATCH[1]}"

if git rev-parse -q --verify "refs/tags/$version" >/dev/null; then
  fail "$version is already released. Nothing was uploaded. Use the next version number."
fi

# The commit typed must be on main (the newest one, or one before it).
[[ $commit =~ ^[0-9a-fA-F]{7,40}$ ]] || fail "\"$commit\" isn't a commit. Paste the short code you were given, like 86605e4."
main="$(git rev-parse "${3:-origin/main}")"
head="$(git rev-parse -q --verify "$commit^{commit}" 2>/dev/null)" \
  || fail "There's no commit $commit. Check the code you pasted."
git merge-base --is-ancestor "$head" "$main" \
  || fail "$commit isn't on main. Nothing was released. Ask which commit to release."

# The version must be at least the newest released one (catches typos like v1.7.0 for v1.70.0).
newest="$(git tag -l 'v*' | sed -n 's/^v\([0-9]*\.[0-9]*\.[0-9]*\).*/\1/p' | sort -V | tail -n 1)"
if [[ -n $newest && $(printf '%s\n%s\n' "$newest" "$base" | sort -V | head -n 1) != "$newest" ]]; then
  fail "$version is older than the newest release (v$newest). Check the number."
fi

# CHANGELOG.md is the release notes: its top section must be this version.
top="$(git show "$head:CHANGELOG.md" | sed -n 's/^## \([^ ]*\).*/\1/p' | head -n 1)"
[[ $top == "$base" ]] \
  || fail "The top section of CHANGELOG.md is \"## $top\", not \"## $base\". Nothing was released."

echo "$head"
