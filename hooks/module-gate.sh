#!/bin/bash
# module-gate.sh — Wrapper that checks if a module is enabled before running its hook
# Usage: bash module-gate.sh <module-name> <hook-script>
# Example: bash module-gate.sh documentation doc-sync-check.sh
#
# This allows hooks to stay in settings.json permanently.
# Disabling a module makes its hooks silently pass (exit 0).

set -euo pipefail

MODULE_NAME="${1:?Usage: module-gate.sh <module-name> <hook-script>}"
HOOK_SCRIPT="${2:?Usage: module-gate.sh <module-name> <hook-script>}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG="$SCRIPT_DIR/../modules.json"

# If no config file, run hook anyway (graceful fallback)
if [ ! -f "$CONFIG" ]; then
  exec bash "$SCRIPT_DIR/$HOOK_SCRIPT"
fi

# Check if module is enabled
ENABLED=$(python3 -c "
import json
with open('$CONFIG') as f:
    d = json.load(f)
m = d.get('modules', {}).get('$MODULE_NAME', {})
print('true' if m.get('enabled', True) else 'false')
" 2>/dev/null || echo "true")

if [ "$ENABLED" = "false" ]; then
  # Module disabled — pass through silently
  # Consume stdin so the calling process doesn't hang
  cat > /dev/null
  exit 0
fi

# Module enabled — forward stdin to the actual hook
exec bash "$SCRIPT_DIR/$HOOK_SCRIPT"
