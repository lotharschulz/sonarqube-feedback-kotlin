#!/usr/bin/env bash
# post-edit-fmt.sh — wired to PostToolUse (Edit|Write).
#
# Cheap, silent, per-file `ktlint --format` after every edit. Always exits 0, so it can never
# block and can never contribute to a Stop-retry loop.
#
# This does NOT reintroduce the per-tool-call verification the Editor Loop post argues
# against: that objection is about running the whole verify.sh (~30s) on every tool
# call, which would void the cache. Formatting one file is cheap. What it buys is that
# most ktlint failures never reach stop-verify.sh; the ones ktlint cannot autocorrect do.
set -euo pipefail
IFS=$'\n\t'

input=$(cat)

# Extract the edited file's path. Fail open if jq is missing or the input is unparsable.
if command -v jq >/dev/null 2>&1; then
  file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty') || file=""
else
  file=""
fi

[ -z "$file" ] && exit 0          # not a single-file edit — nothing to do
[ -f "$file" ] || exit 0          # file no longer exists — nothing to do
case "$file" in
  *.kt|*.kts) ;;
  *) exit 0 ;;                    # not Kotlin source — ktlint has nothing to do here
esac

# Without a JDK ktlint fails, and the best-effort call below would hide that.
source "$(dirname "$0")/java-env.sh"

# Best-effort: a file that ktlint cannot parse stays untouched, and the real syntax
# error surfaces properly through stop-verify.sh at the end of the turn.
ktlint --format "$file" >/dev/null 2>&1 || true
exit 0
