#!/bin/bash
# demo.sh — See what the starter kit enforces
# Usage: bash test/demo.sh
#
# Simulates real scenarios and shows how hooks respond.
# No Claude API calls. Instant. Free. Deterministic.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

green()  { echo -e "\033[32m$1\033[0m"; }
orange() { echo -e "\033[38;5;208m$1\033[0m"; }
red()    { echo -e "\033[31m$1\033[0m"; }
bold()   { echo -e "\033[1m$1\033[0m"; }
dim()    { echo -e "\033[2m$1\033[0m"; }

PASS=0; FAIL=0
check_enforced() {
  local exit="$1" label="$2"
  if [ "$exit" -eq 2 ]; then
    orange "    🔧 ENFORCED — $label"; PASS=$((PASS+1))
  else
    red "    ❌ Expected enforcement, got exit=$exit"; FAIL=$((FAIL+1))
  fi
}
check_passed() {
  local exit="$1" label="$2"
  if [ "$exit" -eq 0 ]; then
    green "    ✅ PASSED — $label"; PASS=$((PASS+1))
  else
    red "    ❌ Expected pass, got exit=$exit"; FAIL=$((FAIL+1))
  fi
}

W=80
sep() { printf "  "; printf '─%.0s' $(seq 1 $W); echo ""; }

run_hook() {
  local input="$1"
  shift
  HOOK_OUTPUT=""
  HOOK_EXIT=0
  HOOK_OUTPUT=$(echo "$input" | bash "$@" 2>&1) || HOOK_EXIT=$?
}

bold ""
bold "╔══════════════════════════════════════════════════════════════════╗"
bold "║                  Claude Code Starter Kit — Demo                  ║"
bold "║                 What changes. What gets enforced.                ║"
bold "╚══════════════════════════════════════════════════════════════════╝"
echo ""

# ─── Setup temp project ──────────────────────────────────

TMPDIR=$(mktemp -d)
cd "$TMPDIR"
git init -q
git config user.email "demo@test.com"
git config user.name "Demo"

mkdir -p .claude/hooks
cp "$SCRIPT_DIR"/hooks/*.sh .claude/hooks/
cp "$SCRIPT_DIR"/modules.json .claude/
cp "$SCRIPT_DIR"/modules.sh .claude/
chmod +x .claude/hooks/*.sh .claude/modules.sh

printf "# Changelog\n\n## [Unreleased]\n" > CHANGELOG.md
printf "# Infrastructure\n\n| Service | Port |\n|---------|------|\n" > INFRASTRUCTURE.md
git add -A
git commit -q -m "init"

H="$TMPDIR/.claude/hooks"
JSON_CWD='{"cwd":"'"$TMPDIR"'"}'

# ═════════════════════════════════════════════════════════
# SCENARIO 1
# ═════════════════════════════════════════════════════════

bold "  Scenario 1: Code changed without updating CHANGELOG"
sep
echo ""
dim "  Before (without starter kit):"
echo "    Claude finishes the session. CHANGELOG stays unchanged."
echo "    Nothing prevents this."
echo ""
bold "  After (with starter kit):"

echo "def hello(): pass" > app.py
git add app.py

run_hook "$JSON_CWD" "$H/doc-sync-check.sh"
check_enforced "$HOOK_EXIT" "Claude must update CHANGELOG.md before session can end"

git checkout -- . 2>/dev/null; git clean -fd -q 2>/dev/null
echo ""

# ═════════════════════════════════════════════════════════
# SCENARIO 2
# ═════════════════════════════════════════════════════════

bold "  Scenario 2: Infrastructure changed without updating docs"
sep
echo ""
dim "  Before (without starter kit):"
echo "    Claude creates docker-compose.yml and moves on."
echo "    INFRASTRUCTURE.md is stale — nobody knows which port maps where."
echo ""
bold "  After (with starter kit):"

printf "services:\n  cache:\n    image: redis:7\n    ports:\n      - '6379:6379'\n" > docker-compose.yml
git add docker-compose.yml

run_hook "$JSON_CWD" "$H/doc-sync-check.sh"
check_enforced "$HOOK_EXIT" "Claude must update INFRASTRUCTURE.md before session can end"

git checkout -- . 2>/dev/null; git clean -fd -q 2>/dev/null
echo ""

# ═════════════════════════════════════════════════════════
# SCENARIO 3
# ═════════════════════════════════════════════════════════

bold "  Scenario 3: Vague commit message"
sep
echo ""
dim "  Before (without starter kit):"
echo '    Claude commits with message: "update code"'
echo "    Git log becomes useless."
echo ""
bold "  After (with starter kit):"

BAD_INPUT=$(python3 -c "import json; print(json.dumps({'tool_input':{'command':'git commit -m \"update code\"'},'cwd':'$TMPDIR'}))")
run_hook "$BAD_INPUT" "$H/pre-commit-guard.sh"
check_enforced "$HOOK_EXIT" "Commit message rewritten to Conventional Commits format"
dim '    Rejected: "update code"'

GOOD_INPUT=$(python3 -c "import json; print(json.dumps({'tool_input':{'command':'git commit -m \"feat(api): add caching layer\"'},'cwd':'$TMPDIR'}))")
run_hook "$GOOD_INPUT" "$H/pre-commit-guard.sh"
check_passed "$HOOK_EXIT" '"feat(api): add caching layer" accepted'

echo ""

# ═════════════════════════════════════════════════════════
# SCENARIO 4
# ═════════════════════════════════════════════════════════

bold "  Scenario 4: Hardcoded secrets about to be committed"
sep
echo ""
dim "  Before (without starter kit):"
echo '    Claude writes API_KEY = "sk-1234..." and commits.'
echo "    Secret is in git history forever."
echo ""
bold "  After (with starter kit):"

echo 'API_KEY = "sk-1234567890abcdef"' > config.py
git add config.py

SECRET_INPUT=$(python3 -c "import json; print(json.dumps({'tool_input':{'command':'git commit -m \"feat: add config\"'},'cwd':'$TMPDIR'}))")
run_hook "$SECRET_INPUT" "$H/pre-commit-guard.sh"
check_enforced "$HOOK_EXIT" "Secret detected — Claude must move it to .env before committing"

git checkout -- . 2>/dev/null; git clean -fd -q 2>/dev/null
echo ""

# ═════════════════════════════════════════════════════════
# SCENARIO 5
# ═════════════════════════════════════════════════════════

bold "  Scenario 5: Build fails 3 times in a row"
sep
echo ""
dim "  Before (without starter kit):"
echo "    Claude retries the same failing approach indefinitely."
echo "    Burns tokens for minutes. You come back to no progress."
echo ""
bold "  After (with starter kit):"

TEST_SESSION="demo-$$"
for i in 1 2 3; do
  FAIL_INPUT=$(python3 -c "import json; print(json.dumps({'session_id':'$TEST_SESSION','tool_response':{'exit_code':1},'tool_input':{'command':'npm test'}}))")
  run_hook "$FAIL_INPUT" "$H/afk-watchdog.sh"
done

if echo "$HOOK_OUTPUT" | grep -q "block"; then
  orange "    🔧 ENFORCED — Claude must stop, document the blocker, and move on"; PASS=$((PASS+1))
else
  red "    ❌ Not enforced after 3 failures"; FAIL=$((FAIL+1))
fi

OK_INPUT=$(python3 -c "import json; print(json.dumps({'session_id':'$TEST_SESSION','tool_response':{'exit_code':0},'tool_input':{'command':'echo ok'}}))")
run_hook "$OK_INPUT" "$H/afk-watchdog.sh"
COUNTER=$(cat "/tmp/claude-afk-${TEST_SESSION}" 2>/dev/null || echo "?")
if [ "$COUNTER" = "0" ]; then
  green "    ✅ PASSED — Counter resets on success, only consecutive failures count"; PASS=$((PASS+1))
else
  red "    ❌ Counter not reset (got: $COUNTER)"; FAIL=$((FAIL+1))
fi

rm -f "/tmp/claude-afk-${TEST_SESSION}" "/tmp/claude-afk-log-${TEST_SESSION}.txt"
echo ""

# ═════════════════════════════════════════════════════════
# SCENARIO 6
# ═════════════════════════════════════════════════════════

bold "  Scenario 6: Disabled module is not enforced"
sep
echo ""
dim "  Use case:"
echo "    You're prototyping and don't need changelog enforcement."
echo '    Run: bash .claude/modules.sh disable docs'
echo ""

bash "$TMPDIR/.claude/modules.sh" disable documentation > /dev/null 2>&1

echo "def hello(): pass" > app.py
git add app.py

bold "  After disabling:"
run_hook "$JSON_CWD" "$H/module-gate.sh" "documentation" "doc-sync-check.sh"
check_passed "$HOOK_EXIT" "Module disabled — hook silently skipped"
echo "    Claude finishes normally. No docs required."

bash "$TMPDIR/.claude/modules.sh" enable all > /dev/null 2>&1

echo ""
bold "  After re-enabling:"
run_hook "$JSON_CWD" "$H/module-gate.sh" "documentation" "doc-sync-check.sh"
check_enforced "$HOOK_EXIT" "Module re-enabled — enforcement is back"

git checkout -- . 2>/dev/null; git clean -fd -q 2>/dev/null

# ─── Summary ─────────────────────────────────────────────

echo ""
sep
TOTAL=$((PASS + FAIL))
if [ "$FAIL" -eq 0 ]; then
  bold ""
  green "  All $TOTAL checks passed."
else
  bold ""
  red "  $FAIL/$TOTAL checks failed."
fi
echo ""
echo "  These hooks run automatically during Claude Code sessions."
echo "  Rules tell Claude what to do. Hooks enforce it when Claude forgets."
echo ""
echo "  Get started:"
echo "    cp -r .claude/ your-project/.claude/"
echo '    Then: "Read .claude/setup/SKILL.md and configure this project"'
sep

rm -rf "$TMPDIR"
