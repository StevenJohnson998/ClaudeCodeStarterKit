#!/bin/bash
# doc-sync-check.sh — Stop hook
# Verifies that documentation was updated in the same session as code changes.
# Returns exit code 2 to BLOCK Claude from stopping if docs are out of sync.
#
# Dependencies: git, python3 (no jq required)

set -euo pipefail

INPUT=$(cat)
WORK_DIR=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('cwd','.'))" 2>/dev/null || echo ".")
cd "$WORK_DIR" 2>/dev/null || exit 0

# Skip if not a git repo
git rev-parse --is-inside-work-tree &>/dev/null || exit 0

# Get all changed files (staged + unstaged + untracked)
CHANGED=$(git diff --name-only HEAD 2>/dev/null; git diff --name-only --cached 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null)

[ -z "$CHANGED" ] && exit 0

CODE_CHANGED=$(echo "$CHANGED" | grep -cE '\.(py|js|ts|jsx|tsx|go|rs|java|rb|php|sh|sql)$' || true)
INFRA_CHANGED=$(echo "$CHANGED" | grep -cE '(docker-compose|Dockerfile|\.env|caddy|nginx|\.conf)$' || true)

MISSING=""

if [ "$CODE_CHANGED" -gt 0 ] && ! echo "$CHANGED" | grep -qi "CHANGELOG"; then
  MISSING="$MISSING\n- CHANGELOG.md not updated (code files were modified)"
fi

if [ "$INFRA_CHANGED" -gt 0 ] && ! echo "$CHANGED" | grep -qi "INFRASTRUCTURE"; then
  MISSING="$MISSING\n- INFRASTRUCTURE.md not updated (infra files were modified)"
fi

if [ -n "$MISSING" ]; then
  echo -e "📋 Documentation sync check FAILED:\n$MISSING\n\nUpdate the documentation before finishing." >&2
  exit 2
fi

echo "✅ Documentation is in sync with code changes."
exit 0
