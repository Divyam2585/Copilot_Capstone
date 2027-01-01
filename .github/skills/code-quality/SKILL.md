---
name: code-quality
description: "Checklist and method for judging code quality of a change: correctness, error handling, clarity, duplication, test strength, and layering. Used by sdlc-code-review (read-only), and by sdlc-implementation as a self-check before reporting."
user-invocable: false
---

# Code quality

## Method

1. Start from the diff (`git diff`, `git status`), then trace each changed behavior to an acceptance criterion and to the test that proves it.
2. Read the callers and the tests around the change, not just the changed lines.
3. Report only what the evidence supports. Mark each item confirmed, or as a question if you could not verify it.

## Checklist

- **Correctness:** off-by-one and boundary handling, null and empty input, ordering (due date with nulls last, then id), time zone and clock use, integer overflow, concurrency on shared state.
- **Errors:** failures throw a typed exception mapped in `GlobalExceptionHandler`; nothing swallows an exception; no 500 for bad input.
- **Layering:** controller -> service -> repository; no entity leaks past the DTOs; no business rule in a controller.
- **Clarity:** names say what things are; methods do one thing; no dead or commented-out code; no magic numbers.
- **Duplication:** the new code reuses an existing helper instead of copying one.
- **Tests:** they fail if the behavior breaks (assert on values, not only on status); they cover both success and failure; no dependence on order, date or leftover data; nothing skipped or weakened to pass.
- **Scope:** the diff holds only what the plan approved; no unrelated refactor; no new dependency unless the plan lists it.
- **Docs:** `README.md` and API notes match the behavior.

## Findings format

For each finding: `file:line`, impact, evidence, recommended fix, blocking or advisory, confidence. Most severe first. If there are no findings, say what you checked and what you could not verify. Do not say tests passed unless you ran them (the reviewer does not).

For security-specific checks use the `security-scanning` skill.
