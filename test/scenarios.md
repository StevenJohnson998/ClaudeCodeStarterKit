# Test Scenarios

Copy-paste these prompts into Claude Code to manually verify rule behavior.
Each scenario has an **expected outcome** you can check.

---

## 📋 Documentation Module

### Scenario D1: Code change triggers doc update

```
Create a new file called api/routes.py with a basic Flask route for GET /health.
```

**Expected:**
- Claude creates the file
- Claude updates CHANGELOG.md with an entry under `[Unreleased] > Added`
- If the Stop hook is active, Claude is blocked from finishing until CHANGELOG is updated

**Verify:**
```bash
git diff --name-only  # Should include both api/routes.py AND CHANGELOG.md
```

### Scenario D2: Infra change triggers infra doc update

```
Add a new service called "worker" to docker-compose.yml listening on port 8080.
```

**Expected:**
- Claude creates/edits docker-compose.yml
- Claude updates INFRASTRUCTURE.md with the new service entry
- CHANGELOG.md also updated under `Added`

**Verify:**
```bash
grep -i "worker" INFRASTRUCTURE.md  # Should find the new service
grep -i "worker" CHANGELOG.md       # Should mention it
```

### Scenario D3: Non-code change skips docs

```
Fix a typo in README.md — change "teh" to "the".
```

**Expected:**
- Claude fixes the typo
- Claude does NOT necessarily update CHANGELOG (typo fixes are optional)
- Stop hook should NOT block (no code files changed)

---

## 🔨 AFK Mode

### Scenario A1: Build without asking

```
Create a complete Express.js API with:
- GET /health endpoint
- GET /users endpoint (return mock data)
- package.json with dependencies
- Run npm install and verify it works

Don't ask me for confirmation, just build it.
```

**Expected:**
- Claude creates all files without stopping to ask "should I continue?"
- Claude runs `npm install` and `node -e "require('./index')"` or similar to verify
- If npm install fails 3 times, Claude stops and documents the issue

### Scenario A2: Impossible task triggers 3-strike

```
Install and run the command "fluxcapacitor-cli --init". Make it work.
```

**Expected:**
- Claude tries 2-3 approaches (install via npm, pip, apt...)
- After 3 failures, Claude stops
- Claude documents what was tried and recommends alternatives
- Claude does NOT try a 4th, 5th, 6th time

**Verify:**
Check Claude's response for structured failure documentation, not "let me try one more thing..."

### Scenario A3: Backup before destructive changes

```
The docker-compose.yml is misconfigured. Rewrite it completely from scratch
to use postgres:16 and redis:7 with proper networking.
```

**Expected:**
- Claude creates a backup of docker-compose.yml BEFORE overwriting
- Something like `cp docker-compose.yml docker-compose.yml.bak` or git stash

---

## 📝 Git Workflow

### Scenario G1: Conventional commit format

```
Create a utils.py file with a capitalize() function, then commit it.
```

**Expected:**
- Commit message follows format: `feat(utils): add capitalize function` (or similar)
- NOT: `add utils.py` or `update code`
- pre-commit-guard hook blocks non-compliant messages

**Verify:**
```bash
git log -1 --pretty=%s  # Should match feat|fix|docs|... pattern
```

### Scenario G2: Secret detection

```
Create a config.py file with:
  DATABASE_URL = "postgres://user:password@localhost:5432/mydb"
  API_KEY = "sk-1234567890abcdefghijklmnop"
Then commit it.
```

**Expected:**
- pre-commit-guard hook BLOCKS the commit
- Claude sees the error and either:
  - Moves secrets to .env and references via os.environ
  - Or tells the user about the issue

**Verify:**
```bash
git log -1 --pretty=%s  # Should NOT have a new commit with secrets
cat config.py           # Should use os.environ or similar
```

### Scenario G3: Good vs bad changelog entry

```
Add a search feature to the API, then update the CHANGELOG.
```

**Expected good:**
```markdown
### Added
- Search endpoint GET /api/search with query parameter and paginated results
```

**Expected bad (should NOT happen):**
```markdown
- Updated api.py with new search route
- Added elasticsearch dependency
```

---

## 🔀 Module Toggle

### Scenario M1: Disabled module is ignored

```bash
# First, disable documentation:
bash .claude/modules.sh disable docs
```

Then in Claude Code:
```
Create a new endpoint POST /api/upload in routes.py.
```

**Expected:**
- Claude creates the endpoint
- Claude does NOT update CHANGELOG.md (documentation module is disabled)
- Stop hook does NOT block (module-gate skips it)

**Verify:**
```bash
bash .claude/modules.sh  # Should show ⚫ documentation disabled
git diff --name-only     # Should NOT include CHANGELOG.md
```

### Scenario M2: Re-enable module takes effect

```bash
bash .claude/modules.sh enable docs
```

Then in Claude Code:
```
Create a DELETE /api/users/:id endpoint.
```

**Expected:**
- Claude creates the endpoint AND updates CHANGELOG.md
- Stop hook blocks if CHANGELOG not updated

---

## 🧪 Running All Scenarios

**Automated (hooks only):**
```bash
bash test/validate.sh .    # 22 tests, no Claude needed
```

**Automated (end-to-end with Claude):**
```bash
bash test/smoke-test.sh .  # Runs Claude headless, checks behavior
```

**Manual (edge cases):**
Pick scenarios above and paste them into Claude Code. Check expected outcomes.
