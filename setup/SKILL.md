# Setup Skill — Claude Code Starter Kit

## Description
Interactive setup that generates a personalized Claude Code configuration.
Instead of copying generic files, this skill asks questions and generates
config tailored to the user's project.

## When to use
- Setting up Claude Code for a new project
- Migrating from a flat CLAUDE.md to modular rules
- Onboarding a team member to an existing Claude Code setup

## Setup Flow

### Step 1: Gather Project Info

Ask the user these questions (skip any they've already answered):

1. **Project name** — used in CLAUDE.md header and container names
2. **One-line description** — what does this project do?
3. **Stack** — languages, frameworks, databases, deployment target
4. **Repo structure** — monorepo? multi-service? single app?
5. **Deployment** — Docker? Kubernetes? Serverless? VPS? PaaS?
6. **Team size** — solo, small team (2-5), larger team?
7. **Git hosting** — GitHub, GitLab, self-hosted?
8. **Main branch name** — main, master, production?
9. **Existing docs** — is there already a README, CHANGELOG, or infra doc?

### Step 2: Generate Configuration

Based on answers, generate these files:

```
.claude/
├── CLAUDE.md                    # From template, filled with project info
├── rules/
│   ├── documentation.md         # Always included
│   ├── afk-mode.md             # Always included
│   └── git-workflow.md          # Always included
├── hooks/
│   ├── doc-sync-check.sh       # Stop hook — doc verification
│   ├── afk-watchdog.sh         # PostToolUse — failure tracking
│   └── pre-commit-guard.sh     # PreToolUse — secret/format checks
└── settings.json                # Hooks wiring (project-level)
```

### Step 3: Adapt to Stack

**If Docker/containers:**
- Add container naming convention to CLAUDE.md
- Configure doc-sync-check.sh to also watch Dockerfile/compose changes

**If serverless:**
- Replace container references with function/endpoint references in templates
- Adjust INFRASTRUCTURE.md template for Lambda/Cloud Functions

**If team > 1:**
- Add PR template to git-workflow.md
- Suggest branch protection rules

**If monorepo:**
- Add per-package changelog guidance
- Adjust doc-sync paths for workspace structure

### Step 4: Dry Run

Before writing any files, show the user:

```
📋 Here's what I'll create:

.claude/CLAUDE.md (42 lines)
  → Project context, stack, environments, quick reference

.claude/rules/documentation.md (85 lines)
  → Doc sync rules, changelog format, infra doc triggers

.claude/rules/afk-mode.md (65 lines)
  → 3-strike rule, session logging, token conservation

.claude/rules/git-workflow.md (78 lines)
  → Conventional commits, branch strategy, pre-commit checklist

.claude/hooks/doc-sync-check.sh
  → Blocks session end if docs not updated with code changes

.claude/hooks/afk-watchdog.sh
  → Warns after 3 consecutive command failures

.claude/hooks/pre-commit-guard.sh
  → Blocks commits with secrets or bad message format

.claude/settings.json
  → Hooks wiring

Shall I proceed? (You can also ask me to skip any file)
```

### Step 5: Bootstrap Existing Docs

If the project already has code but no CHANGELOG or INFRASTRUCTURE doc:

1. Scan the project to understand current state
2. Generate initial CHANGELOG.md from recent git history (if available)
3. Generate initial INFRASTRUCTURE.md by scanning docker-compose, Dockerfiles, config files
4. Present drafts for user approval before writing

## Template Variables Reference

| Variable | Description | Example |
|----------|-------------|---------|
| `{{PROJECT_NAME}}` | Project identifier | `joboptim` |
| `{{PROJECT_DESCRIPTION}}` | One-liner | `AI-powered job matching platform` |
| `{{STACK_DESCRIPTION}}` | Tech stack summary | `Python/FastAPI, PostgreSQL, Redis, Docker` |
| `{{PROJECT_STRUCTURE}}` | Directory tree | (generated from scan) |
| `{{INFRA_DOC}}` | Infrastructure doc path | `INFRASTRUCTURE.md` |
| `{{MAIN_BRANCH}}` | Primary branch | `main` |
| `{{DEPLOY_COMMAND}}` | How to deploy | `docker compose up -d` |
| `{{TEST_COMMAND}}` | How to run tests | `pytest` |
| `{{DOMAIN}}` | Project domain | `iamagique.dev` |
| `{{NETWORK}}` | Docker network name | `shared-network` |
| `{{ENV_SUFFIX}}` | Environment suffix | `test`, `prod` |
| `{{ENVIRONMENTS_TABLE}}` | Env table rows | (generated) |
| `{{PROJECT_ROOT}}` | Absolute project path | `/home/user/project` |

## Validation After Setup

After generating all files, verify the setup works:

```bash
# 1. Check all rule files are loadable
find .claude/rules -name "*.md" -exec echo "✅ Found: {}" \;

# 2. Check hooks are executable
chmod +x .claude/hooks/*.sh
for hook in .claude/hooks/*.sh; do
  bash -n "$hook" && echo "✅ Syntax OK: $hook" || echo "❌ Syntax error: $hook"
done

# 3. Check settings.json is valid JSON
jq . .claude/settings.json > /dev/null && echo "✅ settings.json valid" || echo "❌ settings.json invalid"

# 4. Verify hooks can read git state (if git repo)
if git rev-parse --is-inside-work-tree &>/dev/null; then
  echo "✅ Git repo detected — hooks will work"
else
  echo "⚠️ Not a git repo — doc-sync-check and pre-commit-guard will be skipped"
fi
```

Tell the user: "Your setup is ready. Try making a code change and see if Claude reminds you to update the docs when you finish."
