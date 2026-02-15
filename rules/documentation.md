# Documentation Sync

## Principle

Documentation updated in the **same session** as the code change. Not later. Not in a follow-up.
If you changed behavior, you update the docs before finishing.

## What triggers a doc update

Any of these actions means documentation must be updated **before the session ends**:

| Action | Update target |
|--------|--------------|
| New container or service added | `{{INFRA_DOC}}` |
| Port, domain, or endpoint changed | `{{INFRA_DOC}}` |
| New environment variable required | `{{INFRA_DOC}}` + `.env.example` |
| New feature or user-facing change | `CHANGELOG.md` + `FEATURES.md` |
| Bug fix | `CHANGELOG.md` |
| Dependency added or removed | `CHANGELOG.md` |
| Breaking change | `CHANGELOG.md` (with ⚠️ prefix) |
| New CLI command or API route | `README.md` |
| File/folder structure changed | `README.md` (if structure section exists) |

## CHANGELOG format

Use [Keep a Changelog](https://keepachangelog.com/) with an Unreleased section:

### ✅ Good changelog entry

```markdown
## [Unreleased]

### Added
- Job matching endpoint POST /api/jobs/match that returns scored results
- Rate limiting middleware (100 req/min per IP)

### Fixed
- PDF parser crashing on files > 10MB — now streams in chunks

### Changed
- ⚠️ Auth tokens now expire after 24h instead of 7 days
```

### ❌ Bad changelog entry

```markdown
## Changes
- Updated code
- Fixed bugs
- Added new feature
- Various improvements
```

Why it's bad: no specifics, no categories, no way to know what actually changed.

### ❌ Also bad

```markdown
## v0.3.17
- Modified job_matcher.py line 142-189 to use cosine similarity
- Refactored utils/pdf.py extract_text() to handle edge case
- Updated requirements.txt with new pinned versions
```

Why it's bad: implementation details, not user-facing changes. Nobody cares which line changed.

## Versioning strategy

**Don't version every commit.** Accumulate under `[Unreleased]`.

Assign a version number only when deploying:

| Change type | Version bump | Example |
|------------|-------------|---------|
| Bug fixes, typos, small corrections | PATCH (0.0.x) | 0.2.1 → 0.2.2 |
| New features, new endpoints, new services | MINOR (0.x.0) | 0.2.2 → 0.3.0 |
| Breaking changes, migrations, architecture | MAJOR (x.0.0) | 0.3.0 → 1.0.0 |

To release: move `[Unreleased]` content under a new version header with today's date.

## `{{INFRA_DOC}}` is the single source of truth

This file documents **what's running, where, and how to reach it**. It is:
- The first place to look when something breaks
- The only file that maps containers ↔ ports ↔ domains ↔ networks
- Updated **every time** infrastructure changes, no exceptions

### ✅ Good infra entry

```markdown
## {{PROJECT_NAME}} ({{ENVIRONMENT}})

| Service | Container | Port | Domain | Network |
|---------|-----------|------|--------|---------|
| API | {{PROJECT_NAME}}-api-{{ENV_SUFFIX}} | 3000 | api.{{DOMAIN}} | {{NETWORK}} |
| Worker | {{PROJECT_NAME}}-worker-{{ENV_SUFFIX}} | - | - | {{NETWORK}} |
| DB | postgres-shared | 5432 | - | {{NETWORK}} |
```

### ❌ Bad infra entry

```
The API runs on port 3000 somewhere. There's also a database.
```
