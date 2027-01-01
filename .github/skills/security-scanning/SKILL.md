---
name: security-scanning
description: "Read-only security check of a design or change for the Todo app: secrets, injection, XSS, input validation, error leakage, dependencies and exposed endpoints. Used by sdlc-architecture, sdlc-design-review and sdlc-verification."
user-invocable: false
---

# Security scanning

Read-only. Use the read and search tools, plus the single read-only commands your role allows. Do not install scanners, download anything, or open network connections other than to the local app. If a tool you would want is blocked or missing, report that check as not run.

## What to check

1. **Secrets:** search the changed files and `git diff` for keys, tokens, passwords, connection strings and private keys (patterns such as `password`, `secret`, `token`, `apikey`, `BEGIN PRIVATE KEY`, long base64 or hex strings). Confirm no `.env*` file is touched. Never print a secret you find: cite the location and write `<redacted>`.
2. **Injection:** SQL only through Spring Data methods or `@Query` with bound parameters, with no string concatenation; no `Runtime.exec` or `ProcessBuilder` on user input; no user input in file paths.
3. **XSS:** user-entered text reaches HTML only through the escape helper or `textContent` in `todo-app/src/main/resources/static/app.js`; no `innerHTML` with raw values.
4. **Input validation:** each request field has Bean Validation limits (length, not blank, enum, date); unknown values return 400 in the `ApiError` shape.
5. **Error handling:** responses carry no stack traces, class names or SQL; unknown ids return 404, not 500.
6. **Exposure:** the app has no authentication by design (single-user demo). Flag any new endpoint or actuator or H2 console exposure, and check the documentation does not call the demo production-ready.
7. **Dependencies:** list any new or changed entry in `todo-app/pom.xml` or `tests/package.json`; name, version, and why the plan needs it. Flag any that is unapproved or pinned to a range.
8. **Logging:** no request bodies or personal data in logs.

## Reporting

Rank findings by severity. For each give location, impact, evidence, fix, and whether it blocks. A missing check is a limitation, not a pass. Do not claim the code is "secure"; say which checks ran and what they found.
