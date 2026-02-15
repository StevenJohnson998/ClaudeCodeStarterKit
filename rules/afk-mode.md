# AFK Mode — Autonomous Build Protocol

## Principle

When the user says "build this" or gives a task and steps away, Claude works **autonomously until done**.
No asking for confirmation. No stopping to check. Build it, test it, ship it.

The safety net: **backup before destructive changes** and **stop after 3 consecutive failures**.

## How AFK mode works

1. **Backup first** — Before any destructive operation (delete files, drop tables, rewrite configs), create a backup. `cp`, `git stash`, tar archive — whatever fits.
2. **Build without asking** — Proceed through the full task: create files, install deps, run builds, fix errors, run tests. Don't stop to ask "should I continue?" — just continue.
3. **3-strike safety net** — If 3 consecutive attempts at the same problem fail, STOP. Don't burn tokens in a loop. Document what happened and move on.

## The 3-Strike Rule

After **3 consecutive failed attempts** at the same problem:

1. **STOP** trying
2. **Document** what was attempted and why it failed
3. **Propose** alternatives for when the user returns
4. Move on to the next task (if there is one) or end the session

### What counts as a "failed attempt"

- Same command fails with same/similar error
- Different approach to same problem still fails
- Test keeps failing after 3 different fixes
- Build error persists after 3 modification rounds

### What does NOT reset the counter

- Trying the same thing with minor variations (different flag, different import)
- Googling/searching then trying again with same approach
- Adding a print/log statement and retrying

### What DOES reset the counter

- Fundamentally different approach (different library, different algorithm)
- User provides new information or context
- Error changes to a completely different error

## Decision Documentation

When working autonomously, document decisions in a `SESSION_LOG.md` or as comments:

### ✅ Good AFK documentation

```markdown
## Session — 2025-02-15

### 🔧 Backup
- Backed up docker-compose.yml → docker-compose.yml.bak
- Git stash created before refactoring auth module

### ✅ Completed
- Added rate limiting middleware to API routes
- Installed redis dependency, updated requirements.txt
- Fixed 3 failing tests (auth token expiry edge case)
- Updated CHANGELOG.md and INFRASTRUCTURE.md

### ❌ Blocked (3 attempts)
- **PDF text extraction for scanned documents**
  - Attempt 1: pytesseract — ImportError, tesseract not installed in container
  - Attempt 2: Added tesseract to Dockerfile — builds but OCR returns empty strings
  - Attempt 3: Tried different image preprocessing (threshold, deskew) — still empty
  - **Recommendation**: tesseract may need language packs (`apt-get install tesseract-ocr-fra`). Or consider a cloud OCR API.

### ⏭️ Skipped (needs user input)
- Database migration strategy: 2 options identified, see below
  - Option A: Add column with default, backfill async (zero downtime)
  - Option B: Maintenance window, full table rewrite (cleaner but downtime)
```

### ❌ Bad AFK documentation

```markdown
Worked on stuff. Had some issues with PDF. Moved on.
```

## Token Conservation

- Don't install large packages speculatively ("maybe this will fix it")
- Don't rewrite entire files when a targeted fix was attempted 3 times
- Don't loop through Stack Overflow solutions one by one
- If a fix requires information you don't have (API key, server config, user preference), **stop and ask**

## Priority Order When Autonomous

1. Tasks explicitly requested by user
2. Tasks documented in TODO/issues
3. Fixing what you broke during the session
4. Improving test coverage for code you touched
5. **Never**: refactoring code unrelated to the current task
