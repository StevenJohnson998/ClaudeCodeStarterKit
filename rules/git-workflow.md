# Git Workflow

## Commit Messages

Use [Conventional Commits](https://www.conventionalcommits.org/). The format:

```
type(scope): short description

Optional longer description explaining the "why" not the "what".
```

### Types

| Type | When | Changelog? |
|------|------|-----------|
| `feat` | New feature or capability | Yes — Added |
| `fix` | Bug fix | Yes — Fixed |
| `docs` | Documentation only | No |
| `refactor` | Code change that neither fixes nor adds | No |
| `test` | Adding or fixing tests | No |
| `chore` | Maintenance, deps, CI | Only if user-facing |
| `breaking` | ⚠️ Breaking change | Yes — Changed |

### ✅ Good commit messages

```
feat(api): add job matching endpoint with scoring

POST /api/jobs/match accepts a CV and returns ranked job matches
using cosine similarity. Scores normalized 0-100.
```

```
fix(parser): handle PDFs larger than 10MB

Was loading entire file into memory. Now streams in 1MB chunks.
Fixes timeout on large uploads.
```

```
chore(docker): pin postgres to 16.2-alpine

Previous `latest` tag pulled 17.0 which broke our extensions.
```

### ❌ Bad commit messages

```
update code
```
```
fix stuff
```
```
WIP
```
```
asdfasdf
```
```
feat: changes
```

Why bad: no scope, no description, impossible to understand from git log.

### ❌ Also bad (too granular)

```
fix(parser): change line 42 from split(',') to split(';')
```

Why bad: describes the "what" at code level, not the "why" at feature level.

## Branch Strategy

```
main (or production)
 └── feat/job-matching
 └── fix/pdf-timeout
 └── chore/upgrade-postgres
```

- **Never commit directly to `{{MAIN_BRANCH}}`** without explicit user approval
- Branch names: `type/short-description` (lowercase, hyphens)
- One logical change per branch

## Pre-Commit Checklist

Before committing, verify:

- [ ] Code runs without errors
- [ ] Existing tests still pass (if test suite exists)
- [ ] New code has tests (if test patterns exist in project)
- [ ] `CHANGELOG.md` updated (if user-facing change)
- [ ] `{{INFRA_DOC}}` updated (if infrastructure changed)
- [ ] No secrets, tokens, or credentials in diff
- [ ] No `console.log` / `print()` debugging leftovers
- [ ] `.env.example` updated (if new env vars added)

## Pull Request Structure

### ✅ Good PR description

```markdown
## What
Add job matching endpoint that scores CVs against job listings.

## Why
Users need to find relevant jobs without manually browsing.
Currently no automated matching exists.

## How
- Cosine similarity between CV embeddings and job description embeddings
- Scores normalized 0-100, threshold at 60 for "good match"
- Results paginated (20 per page)

## Testing
- Added 12 unit tests for scoring algorithm
- Tested with 50 sample CVs against 200 job listings
- P95 response time: 340ms

## Checklist
- [x] CHANGELOG.md updated
- [x] Tests pass
- [x] No secrets in diff
```

### ❌ Bad PR description

```markdown
Added stuff. Please review.
```
