---
name: documentation
description: "Write accurate documentation for a change: README and API notes, CHANGELOG entry, and the PR description. Used by sdlc-implementation for docs a change touches and by sdlc-pr for the changelog and PR body."
user-invocable: false
---

# Documentation

## Principles

- Describe what the code does now, checked against the code and the tests. Never document a behavior you have not seen.
- State limitations as they are: no authentication, local H2 database, statistics computed in memory. Do not call the demo production-ready.
- Write plain sentences. No marketing words, no filler, no emoji except the required PR footer.

## README and API notes (implementation)

1. Find the README section the change affects (endpoints, features, running, testing) and edit only it.
2. For an endpoint give method, path, parameters with their limits and defaults, a request and a response example, and the error cases with their status codes. Copy examples from a real call or a test.
3. Remove or fix any sentence the change makes stale.

## CHANGELOG (pr phase)

Add one entry at the top of `CHANGELOG.md` in the existing style: a heading with the story title, then short bullets saying what changed for a user and why. No commit hashes and no PR URL.

## PR description (pr phase)

Follow `.github/skills/sdlc/pr-template.md` in its order, keeping all six sections:

- **Summary:** two to three sentences, what and why.
- **Changes Made:** only files that are in the diff, each with its reason.
- **Test Evidence:** the exact commands and counts from `07-verification.md`. No CI link (the repository has no CI) and no invented result.
- **Known Limitations:** what is unresolved, unverified, out of scope, or not found.
- **Reviewer Checklist:** tied to the acceptance criteria, security and tests.

Never put a secret, token or personal data in any document; write `<redacted>`.
