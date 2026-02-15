#!/bin/bash
# afk-watchdog.sh — PostToolUse hook (matcher: Bash)
# Tracks consecutive command failures. After 3 in a row, injects a warning.
#
# Dependencies: python3 (no jq required)

set -euo pipefail

INPUT=$(cat)
SESSION_ID=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('session_id','default'))" 2>/dev/null || echo "default")
EXIT_CODE=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('tool_response',{}).get('exit_code',0))" 2>/dev/null || echo "0")
COMMAND=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('tool_input',{}).get('command','')[:200])" 2>/dev/null || echo "")

COUNTER_FILE="/tmp/claude-afk-${SESSION_ID}"

# Success? Reset counter
if [ "$EXIT_CODE" = "0" ]; then
  echo "0" > "$COUNTER_FILE"
  exit 0
fi

# Failure — increment counter
CURRENT=$(cat "$COUNTER_FILE" 2>/dev/null || echo "0")
NEXT=$((CURRENT + 1))
echo "$NEXT" > "$COUNTER_FILE"

if [ "$NEXT" -ge 3 ]; then
  echo "0" > "$COUNTER_FILE"
  cat <<'WARN'
{
  "decision": "block",
  "systemMessage": "⚠️ AFK MODE: 3 consecutive failures detected. STOP retrying this approach. You must now: (1) Document what you tried and why it failed, (2) Propose alternatives for the user, (3) Move to the next task or end the session. Do NOT attempt the same fix again."
}
WARN
  exit 0
fi

exit 0
