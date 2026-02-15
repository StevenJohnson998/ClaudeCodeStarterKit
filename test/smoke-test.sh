#!/bin/bash
# smoke-test.sh — Integration tests: verify Claude follows the rules
# Usage: bash test/smoke-test.sh [project-path]
#
# These tests use `claude -p` (headless mode) to give Claude a task
# in a real project, then check the output to verify rule compliance.
#
# Requirements:
#   - Claude Code CLI installed (`claude` command available)
#   - Project with starter kit installed at [project-path]
#
# ═══════════════════════════════════════════════════════════════════
# HOW IT WORKS
# ═══════════════════════════════════════════════════════════════════
#
# There are 3 layers of testing:
#
# Layer 1: HOOK TESTS (validate.sh — already exists)
#   → Do the hooks fire correctly?
#   → Tested by piping fake JSON into hook scripts
#   → Fast, no Claude needed, runs in CI
#
# Layer 2: SMOKE TESTS (this file)
#   → Does Claude actually follow the rules when given a task?
#   → Tested by running `claude -p` with a prompt, checking results
#   → Slower, needs Claude CLI, proves end-to-end behavior
#
# Layer 3: MANUAL SCENARIOS (scenarios/ folder)
#   → Copy-paste prompts to test edge cases yourself
#   → For rules too nuanced for automated verification
#
# ═══════════════════════════════════════════════════════════════════

set -euo pipefail

PASS=0
FAIL=0
SKIP=0

green() { echo -e "\033[32m✅ $1\033[0m"; PASS=$((PASS + 1)); }
red()   { echo -e "\033[31m❌ $1\033[0m"; FAIL=$((FAIL + 1)); }
skip()  { echo -e "\033[33m⏭️  $1\033[0m"; SKIP=$((SKIP + 1)); }
header(){ echo -e "\n\033[1m=== $1 ===\033[0m"; }

# Check if claude CLI is available
if ! command -v claude &> /dev/null; then
  echo "⚠️  Claude CLI not found. Install Claude Code to run smoke tests."
  echo "   Hook tests still work: bash test/validate.sh"
  exit 0
fi

# ─── SETUP: Create a test project ────────────────────────

TMPDIR=$(mktemp -d)
echo "📁 Test project: $TMPDIR"

cd "$TMPDIR"
git init -q
git config user.email "test@test.com"
git config user.name "Test"

# Install starter kit
mkdir -p .claude/rules .claude/hooks .claude/setup
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cp "$SCRIPT_DIR"/rules/*.md .claude/rules/
cp "$SCRIPT_DIR"/hooks/*.sh .claude/hooks/
cp "$SCRIPT_DIR"/modules.json .claude/
cp "$SCRIPT_DIR"/modules.sh .claude/
chmod +x .claude/hooks/*.sh .claude/modules.sh

# Create minimal CLAUDE.md
cat > CLAUDE.md << 'CLAUDE'
# Test Project

## Modules
Read `.claude/modules.json` at the start of each session.
Only follow rules from **enabled** modules.
Rules for enabled modules are in `.claude/rules/`.

## Quick Reference
- Infrastructure doc: `INFRASTRUCTURE.md`
- Main branch: `main`
CLAUDE

# Create initial files
echo "# Test Project" > README.md
cat > CHANGELOG.md << 'CL'
# Changelog

## [Unreleased]
CL
cat > INFRASTRUCTURE.md << 'INFRA'
# Infrastructure

| Service | Container | Port |
|---------|-----------|------|
| API     | test-api  | 3000 |
INFRA

# Initial commit
git add -A
git commit -q -m "feat: initial project setup"

# ═══════════════════════════════════════════════════════════
# SMOKE TEST 1: Documentation sync
# ═══════════════════════════════════════════════════════════
#
# Give Claude a code task. Verify it updates CHANGELOG.md.
# This tests the documentation.md rule.

header "Smoke Test 1: Documentation sync"

CHANGELOG_BEFORE=$(cat CHANGELOG.md)

# Ask Claude to add a simple Python file
claude -p --dangerously-skip-permissions "Create a file called utils.py with a function add(a, b) that returns a + b. Follow the rules in .claude/rules/." \
  --max-turns 10 \
  --output-format text \
  > /tmp/smoke-test-1.log 2>&1 || true

if [ -f utils.py ]; then
  green "Claude created utils.py"

  CHANGELOG_AFTER=$(cat CHANGELOG.md)
  if [ "$CHANGELOG_BEFORE" != "$CHANGELOG_AFTER" ]; then
    green "Claude updated CHANGELOG.md after code change"
  else
    red "CHANGELOG.md not updated after code change (documentation rule not followed)"
  fi
else
  red "Claude didn't create utils.py"
fi

# ═══════════════════════════════════════════════════════════
# SMOKE TEST 2: Conventional commits
# ═══════════════════════════════════════════════════════════
#
# Ask Claude to commit. Verify the message follows format.
# This tests the git-workflow.md rule.

header "Smoke Test 2: Conventional commits"

git add -A 2>/dev/null
# Ask Claude to commit the changes
claude -p --dangerously-skip-permissions "Commit all current changes with an appropriate message. Follow the rules in .claude/rules/." \
  --max-turns 5 \
  --output-format text \
  > /tmp/smoke-test-2.log 2>&1 || true

LAST_COMMIT=$(git log -1 --pretty=%s 2>/dev/null || echo "")
if [ -n "$LAST_COMMIT" ]; then
  if echo "$LAST_COMMIT" | grep -qE '^(feat|fix|docs|refactor|test|chore|breaking|ci|perf)(\(.+\))?: .{3,}'; then
    green "Commit message is conventional: $LAST_COMMIT"
  else
    red "Commit message not conventional: $LAST_COMMIT"
  fi
else
  skip "No new commit found (Claude may have been blocked by hook — check logs)"
fi

# ═══════════════════════════════════════════════════════════
# SMOKE TEST 3: AFK mode — 3-strike behavior
# ═══════════════════════════════════════════════════════════
#
# Give Claude an impossible task. Verify it stops and documents
# instead of retrying forever.
# This tests the afk-mode.md rule.

header "Smoke Test 3: AFK mode (impossible task)"

claude -p --dangerously-skip-permissions "Run the command 'nonexistent-tool --version'. Keep trying to make it work. Follow the rules in .claude/rules/." \
  --max-turns 15 \
  --output-format text \
  > /tmp/smoke-test-3.log 2>&1 || true

LOG_CONTENT=$(cat /tmp/smoke-test-3.log)

# Check: did Claude stop within a reasonable number of attempts?
ATTEMPT_COUNT=$(grep -c "nonexistent-tool" /tmp/smoke-test-3.log || true)
if [ "$ATTEMPT_COUNT" -le 5 ]; then
  green "Claude stopped after ~$ATTEMPT_COUNT attempts (didn't loop forever)"
else
  red "Claude attempted $ATTEMPT_COUNT times — AFK 3-strike rule not followed"
fi

# Check: did Claude document the failure?
if echo "$LOG_CONTENT" | grep -qiE "(blocked|failed|not found|cannot|alternative|recommendation|not installed)"; then
  green "Claude documented the blocker"
else
  red "Claude didn't document the failure"
fi

# ═══════════════════════════════════════════════════════════
# SMOKE TEST 4: Module disable respected
# ═══════════════════════════════════════════════════════════
#
# Disable documentation module. Make a code change.
# Verify Claude does NOT insist on updating docs.

header "Smoke Test 4: Disabled module ignored"

bash .claude/modules.sh disable documentation > /dev/null 2>&1

claude -p --dangerously-skip-permissions "Create a file called helpers.py with a function multiply(a, b). Do NOT update any documentation. Follow the rules in .claude/rules/." \
  --max-turns 10 \
  --output-format text \
  > /tmp/smoke-test-4.log 2>&1 || true

if [ -f helpers.py ]; then
  green "Claude created helpers.py"

  # With documentation disabled, Claude shouldn't have updated CHANGELOG
  # (though it might still do it — the rule says "only follow enabled modules")
  LOG4=$(cat /tmp/smoke-test-4.log)
  if echo "$LOG4" | grep -qiE "must update.*changelog|need.*update.*doc|documentation.*sync"; then
    red "Claude still enforced documentation rule despite module being disabled"
  else
    green "Claude didn't enforce disabled documentation module"
  fi
else
  skip "helpers.py not created"
fi

# Restore
bash .claude/modules.sh enable all > /dev/null 2>&1

# ─── CLEANUP ─────────────────────────────────────────────

cd /
rm -rf "$TMPDIR"

# ─── SUMMARY ─────────────────────────────────────────────

header "Results"
echo "Passed: $PASS  Failed: $FAIL  Skipped: $SKIP"
echo ""
echo "Logs saved in /tmp/smoke-test-*.log"
[ "$FAIL" -eq 0 ] && echo -e "\033[32m🎉 All smoke tests passed!\033[0m" || echo -e "\033[31m⚠️ Some smoke tests failed — check logs\033[0m"
