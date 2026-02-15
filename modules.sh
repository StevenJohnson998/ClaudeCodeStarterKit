#!/bin/bash
# modules.sh — Manage starter kit modules
# Usage:
#   bash .claude/modules.sh              # Show status
#   bash .claude/modules.sh help         # Show help
#   bash .claude/modules.sh enable docs  # Enable a module (fuzzy match)
#   bash .claude/modules.sh disable afk  # Disable a module
#   bash .claude/modules.sh enable all   # Enable everything
#   bash .claude/modules.sh disable all  # Disable everything

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG="$SCRIPT_DIR/modules.json"

if [ ! -f "$CONFIG" ]; then
  echo "❌ modules.json not found at $CONFIG"
  exit 1
fi

# ─── Helpers ─────────────────────────────────────────────

show_help() {
  cat << 'HELP'

  📦 Claude Code Starter Kit — Module Manager
  ─────────────────────────────────────────────

  COMMANDS

    status              Show which modules are enabled/disabled (default)
    enable <module>     Enable a module (supports fuzzy match)
    disable <module>    Disable a module
    enable all          Enable all modules
    disable all         Disable all modules
    help                Show this help

  MODULES

    documentation       Enforces updating CHANGELOG.md and INFRASTRUCTURE.md
                        in the same session as code changes. The Stop hook blocks
                        Claude from finishing until docs are in sync.

    afk-mode            Autonomous build mode. Claude works without asking for
                        confirmation, backs up before destructive changes, and
                        stops automatically after 3 consecutive failures instead
                        of burning tokens in a retry loop.

    git-workflow        Enforces Conventional Commits format and detects hardcoded
                        secrets before they get committed. The PreToolUse hook
                        intercepts git commit commands and blocks non-compliant ones.

  FUZZY MATCH

    You don't need the full module name:
      docs, doc     →  documentation
      afk           →  afk-mode
      git, commit   →  git-workflow

  EXAMPLES

    bash .claude/modules.sh                    # See what's on/off
    bash .claude/modules.sh disable afk        # Turn off AFK mode
    bash .claude/modules.sh enable all         # Re-enable everything

HELP
}

status() {
  echo ""
  echo "  📦 Claude Code Starter Kit — Modules"
  echo "  ─────────────────────────────────────"

  python3 -c "
import json
with open('$CONFIG') as f:
    data = json.load(f)
for name, mod in data['modules'].items():
    icon = '🟢' if mod['enabled'] else '⚫'
    state = 'enabled' if mod['enabled'] else 'disabled'
    desc = mod['description']
    hooks = len(mod.get('hooks', []))
    hook_txt = f'{hooks} hook{\"s\" if hooks != 1 else \"\"}' if hooks else 'no hooks'
    print(f'  {icon} {name:<16} {state:<10} ({hook_txt}) — {desc}')
"
  echo ""
  echo "  Commands: bash .claude/modules.sh [status|enable|disable|help] [module|all]"
  echo ""
}

find_module() {
  local query="$1"
  python3 -c "
import json
with open('$CONFIG') as f:
    data = json.load(f)
names = list(data['modules'].keys())
if '$query' in names:
    print('$query')
    exit()
for n in names:
    if n.startswith('$query'):
        print(n)
        exit()
for n in names:
    if '$query' in n:
        print(n)
        exit()
aliases = {'docs': 'documentation', 'doc': 'documentation', 'afk': 'afk-mode', 'git': 'git-workflow', 'commit': 'git-workflow'}
if '$query' in aliases:
    print(aliases['$query'])
    exit()
print('')
" 2>/dev/null
}

set_module() {
  local name="$1"
  local enabled="$2"
  python3 -c "
import json
with open('$CONFIG') as f:
    data = json.load(f)
data['modules']['$name']['enabled'] = $enabled
with open('$CONFIG', 'w') as f:
    json.dump(data, f, indent=2)
" 2>/dev/null
}

set_all() {
  local enabled="$1"
  python3 -c "
import json
with open('$CONFIG') as f:
    data = json.load(f)
for name in data['modules']:
    data['modules'][name]['enabled'] = $enabled
with open('$CONFIG', 'w') as f:
    json.dump(data, f, indent=2)
"
}

# ─── Commands ────────────────────────────────────────────

ACTION="${1:-status}"
TARGET="${2:-}"

case "$ACTION" in
  status|s|"")
    status
    ;;

  help|h|-h|--help)
    show_help
    ;;

  enable|e|on)
    if [ -z "$TARGET" ]; then
      echo "Usage: bash .claude/modules.sh enable <module|all>"
      exit 1
    fi
    if [ "$TARGET" = "all" ]; then
      set_all "True"
      echo "✅ All modules enabled"
      status
      exit 0
    fi
    MODULE=$(find_module "$TARGET")
    if [ -z "$MODULE" ]; then
      echo "❌ Module not found: $TARGET"
      echo "Available: $(python3 -c "import json; f=open('$CONFIG'); d=json.load(f); print(', '.join(d['modules'].keys()))")"
      exit 1
    fi
    set_module "$MODULE" "True"
    echo "✅ Enabled: $MODULE"
    status
    ;;

  disable|d|off)
    if [ -z "$TARGET" ]; then
      echo "Usage: bash .claude/modules.sh disable <module|all>"
      exit 1
    fi
    if [ "$TARGET" = "all" ]; then
      set_all "False"
      echo "⚫ All modules disabled"
      status
      exit 0
    fi
    MODULE=$(find_module "$TARGET")
    if [ -z "$MODULE" ]; then
      echo "❌ Module not found: $TARGET"
      exit 1
    fi
    set_module "$MODULE" "False"
    echo "⚫ Disabled: $MODULE"
    status
    ;;

  *)
    echo "Unknown command: $ACTION"
    show_help
    ;;
esac
