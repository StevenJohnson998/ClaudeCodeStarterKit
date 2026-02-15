#!/bin/bash
# validate.sh — Test all hooks, rules, and module system
# Usage: bash test/validate.sh [project-path]

set -euo pipefail

PROJECT="${1:-.}"
PASS=0
FAIL=0
HOOKS_DIR="$PROJECT/.claude/hooks"
RULES_DIR="$PROJECT/.claude/rules"
MODULES="$PROJECT/.claude/modules.json"

green() { echo -e "\033[32m✅ $1\033[0m"; PASS=$((PASS + 1)); }
red()   { echo -e "\033[31m❌ $1\033[0m"; FAIL=$((FAIL + 1)); }
header(){ echo -e "\n\033[1m=== $1 ===\033[0m"; }

HOOKS_ABS=$(cd "$HOOKS_DIR" 2>/dev/null && pwd)
RULES_ABS=$(cd "$RULES_DIR" 2>/dev/null && pwd)
MODULES_ABS=$(cd "$(dirname "$MODULES")" 2>/dev/null && pwd)/modules.json

# ─── STRUCTURE ───────────────────────────────────────────

header "Structure"

for rule in documentation.md afk-mode.md git-workflow.md; do
  [ -f "$RULES_ABS/$rule" ] && green "Rule: $rule" || red "Missing rule: $rule"
done

for hook in doc-sync-check.sh afk-watchdog.sh pre-commit-guard.sh module-gate.sh; do
  if [ -f "$HOOKS_ABS/$hook" ]; then
    bash -n "$HOOKS_ABS/$hook" 2>/dev/null && green "Hook: $hook — valid" || red "Hook: $hook — syntax error"
  else
    red "Missing hook: $hook"
  fi
done

[ -f "$MODULES_ABS" ] && green "modules.json found" || red "modules.json missing"

# ─── MODULE MANAGER ──────────────────────────────────────

header "Module manager"

MODSH="$PROJECT/.claude/modules.sh"
if [ -f "$MODSH" ]; then
  # Test status
  OUTPUT=$(bash "$MODSH" status 2>&1)
  echo "$OUTPUT" | grep -q "documentation" && green "Status shows documentation" || red "Status missing documentation"
  echo "$OUTPUT" | grep -q "afk-mode" && green "Status shows afk-mode" || red "Status missing afk-mode"

  # Test disable
  bash "$MODSH" disable documentation > /dev/null 2>&1
  STATE=$(python3 -c "import json; d=json.load(open('$MODULES_ABS')); print(d['modules']['documentation']['enabled'])")
  [ "$STATE" = "False" ] && green "Disable works" || red "Disable failed (state=$STATE)"

  # Test enable
  bash "$MODSH" enable docs > /dev/null 2>&1
  STATE=$(python3 -c "import json; d=json.load(open('$MODULES_ABS')); print(d['modules']['documentation']['enabled'])")
  [ "$STATE" = "True" ] && green "Enable works (fuzzy match 'docs')" || red "Enable failed (state=$STATE)"

  # Test disable all
  bash "$MODSH" disable all > /dev/null 2>&1
  ALL_OFF=$(python3 -c "import json; d=json.load(open('$MODULES_ABS')); print(all(not m['enabled'] for m in d['modules'].values()))")
  [ "$ALL_OFF" = "True" ] && green "Disable all works" || red "Disable all failed"

  # Restore
  bash "$MODSH" enable all > /dev/null 2>&1
else
  red "modules.sh not found"
fi

# ─── MODULE GATE ─────────────────────────────────────────

header "Module gate (hook routing)"

# Test: enabled module → hook runs (should exit 2 for doc-sync on code-only changes)
TMPDIR=$(mktemp -d)
cd "$TMPDIR"
git init -q && git config user.email "t@t.com" && git config user.name "T" && git commit --allow-empty -m "init" -q
echo "x=1" > app.py && git add app.py

ECODE=0
echo '{"cwd":"'"$TMPDIR"'"}' | bash "$HOOKS_ABS/module-gate.sh" documentation doc-sync-check.sh 2>/dev/null || ECODE=$?
[ "$ECODE" = "2" ] && green "Gate: enabled module → hook runs" || red "Gate: enabled module should run hook (exit=$ECODE)"

# Test: disabled module → hook skipped (silent exit 0)
python3 -c "
import json
with open('$MODULES_ABS') as f: d=json.load(f)
d['modules']['documentation']['enabled'] = False
with open('$MODULES_ABS','w') as f: json.dump(d,f,indent=2)
"

ECODE=0
echo '{"cwd":"'"$TMPDIR"'"}' | bash "$HOOKS_ABS/module-gate.sh" documentation doc-sync-check.sh 2>/dev/null || ECODE=$?
[ "$ECODE" = "0" ] && green "Gate: disabled module → hook skipped" || red "Gate: disabled module should skip (exit=$ECODE)"

# Restore
python3 -c "
import json
with open('$MODULES_ABS') as f: d=json.load(f)
d['modules']['documentation']['enabled'] = True
with open('$MODULES_ABS','w') as f: json.dump(d,f,indent=2)
"
cd "$OLDPWD"
rm -rf "$TMPDIR"

# ─── DOC-SYNC-CHECK ─────────────────────────────────────

header "doc-sync-check.sh"

TMPDIR=$(mktemp -d)
cd "$TMPDIR"
git init -q && git config user.email "t@t.com" && git config user.name "T" && git commit --allow-empty -m "init" -q

echo "print('hello')" > app.py && git add app.py
ECODE=0; echo '{"cwd":"'"$TMPDIR"'"}' | bash "$HOOKS_ABS/doc-sync-check.sh" 2>/dev/null || ECODE=$?
[ "$ECODE" = "2" ] && green "Blocks when CHANGELOG missing" || red "Should block (exit=$ECODE)"

echo "## Unreleased" > CHANGELOG.md && git add CHANGELOG.md
ECODE=0; echo '{"cwd":"'"$TMPDIR"'"}' | bash "$HOOKS_ABS/doc-sync-check.sh" 2>/dev/null || ECODE=$?
[ "$ECODE" = "0" ] && green "Passes when CHANGELOG present" || red "Should pass (exit=$ECODE)"

cd "$OLDPWD"; rm -rf "$TMPDIR"

# ─── AFK-WATCHDOG ────────────────────────────────────────

header "afk-watchdog.sh"

TS="validate-$$"
for i in 1 2 3; do
  RESULT=$(python3 -c "import json; print(json.dumps({'session_id':'$TS','tool_response':{'exit_code':1},'tool_input':{'command':'npm test'}}))" \
    | bash "$HOOKS_ABS/afk-watchdog.sh" 2>&1 || true)
done
echo "$RESULT" | grep -q "block" && green "Blocks after 3 failures" || red "Should block after 3 failures"

python3 -c "import json; print(json.dumps({'session_id':'$TS','tool_response':{'exit_code':0},'tool_input':{'command':'echo ok'}}))" \
  | bash "$HOOKS_ABS/afk-watchdog.sh" > /dev/null 2>&1 || true
COUNTER=$(cat "/tmp/claude-afk-${TS}" 2>/dev/null || echo "?")
[ "$COUNTER" = "0" ] && green "Success resets counter" || red "Counter should be 0 (got: $COUNTER)"
rm -f "/tmp/claude-afk-${TS}" "/tmp/claude-afk-log-${TS}.txt"

# ─── PRE-COMMIT-GUARD ───────────────────────────────────

header "pre-commit-guard.sh"

TMPDIR=$(mktemp -d)
cd "$TMPDIR"
git init -q && git config user.email "t@t.com" && git config user.name "T" && git commit --allow-empty -m "init" -q

# Bad message
RESULT=$(python3 -c "import json; print(json.dumps({'tool_input':{'command':'git commit -m \"update stuff\"'},'cwd':'$TMPDIR'}))" \
  | bash "$HOOKS_ABS/pre-commit-guard.sh" 2>&1; echo "EXIT:$?")
echo "$RESULT" | grep -q "EXIT:2" && green "Blocks bad commit message" || red "Should block bad message"

# Good message
RESULT=$(python3 -c "import json; print(json.dumps({'tool_input':{'command':'git commit -m \"feat(api): add endpoint\"'},'cwd':'$TMPDIR'}))" \
  | bash "$HOOKS_ABS/pre-commit-guard.sh" 2>&1; echo "EXIT:$?")
echo "$RESULT" | grep -q "EXIT:0" && green "Allows good commit message" || red "Should allow good message"

# Secret
echo 'API_KEY = "sk-1234567890abcdef"' > config.py && git add config.py
RESULT=$(python3 -c "import json; print(json.dumps({'tool_input':{'command':'git commit -m \"feat: config\"'},'cwd':'$TMPDIR'}))" \
  | bash "$HOOKS_ABS/pre-commit-guard.sh" 2>&1; echo "EXIT:$?")
echo "$RESULT" | grep -q "EXIT:2" && green "Detects secrets" || red "Should detect secrets"

cd "$OLDPWD"; rm -rf "$TMPDIR"

# ─── SUMMARY ─────────────────────────────────────────────

header "Results"
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ] && echo -e "\033[32m🎉 All tests passed!\033[0m" || echo -e "\033[31m⚠️ Some tests failed\033[0m"
exit $FAIL
