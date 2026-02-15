#!/bin/bash
# pre-commit-guard.sh — PreToolUse hook (matcher: Bash)
# Blocks git commits with secrets or non-conventional messages.
#
# Dependencies: git, python3 (no jq required)

set -euo pipefail

# Save stdin — we need to parse it multiple times
INPUT=$(cat)

# Extract fields using python
COMMAND=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('tool_input',{}).get('command',''))" 2>/dev/null || echo "")
WORK_DIR=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('cwd','.'))" 2>/dev/null || echo ".")

# Only intercept git commit commands
echo "$COMMAND" | grep -q "git commit" || exit 0

cd "$WORK_DIR" 2>/dev/null || exit 0

ERRORS=""

# Check staged files for secrets
STAGED=$(git diff --cached --name-only 2>/dev/null || echo "")
if [ -n "$STAGED" ]; then
  SECRETS_FOUND=$(git diff --cached -U0 2>/dev/null | grep -iE \
    "(api[_-]?key|secret[_-]?key|password|token|private[_-]?key)\s*[=:]\s*[\"'][^\"']{8,}" \
    || true)

  if [ -n "$SECRETS_FOUND" ]; then
    ERRORS="${ERRORS}\n🔐 SECRETS DETECTED in staged changes"
  fi

  ENV_STAGED=$(echo "$STAGED" | grep -E '^\.env$|^\.env\.(local|production|staging)$' || true)
  if [ -n "$ENV_STAGED" ]; then
    ERRORS="${ERRORS}\n🔐 .env file staged for commit: $ENV_STAGED"
  fi
fi

# Extract commit message using python
COMMIT_MSG=$(echo "$INPUT" | python3 -c "
import sys, json, re
d = json.load(sys.stdin)
cmd = d.get('tool_input', {}).get('command', '')
# Match -m followed by quoted string (single or double quotes)
m = re.search(r'-m\s+[\"' + \"'\" + r'](.*?)[\"' + \"'\" + r']', cmd)
if m:
    print(m.group(1))
" 2>/dev/null || echo "")

if [ -n "$COMMIT_MSG" ]; then
  VALID=$(echo "$COMMIT_MSG" | grep -cE '^(feat|fix|docs|refactor|test|chore|breaking|ci|perf)(\(.+\))?: .{3,}' || true)
  if [ "$VALID" = "0" ]; then
    ERRORS="${ERRORS}\n📝 Commit message doesn't follow Conventional Commits."
    ERRORS="${ERRORS}\nExpected: type(scope): description"
    ERRORS="${ERRORS}\nGot: $COMMIT_MSG"
  fi
fi

if [ -n "$ERRORS" ]; then
  echo -e "🚫 Pre-commit check FAILED:\n$ERRORS" >&2
  exit 2
fi

exit 0
