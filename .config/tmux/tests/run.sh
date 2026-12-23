#!/usr/bin/env bash
# Run the tmux-worktree / agent-session test suite.
#
#   tests/run.sh            run everything
#   tests/run.sh test_worktree   run one file (with or without .bats)
#
# Requires bats-core:  brew install bats-core
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"

command -v bats >/dev/null 2>&1 || {
    echo "bats not found. Install with: brew install bats-core" >&2
    exit 1
}

if [ $# -gt 0 ]; then
    f="$1"; [ "${f%.bats}" = "$f" ] && f="$f.bats"
    exec bats "$here/$f"
fi
exec bats "$here"/*.bats
