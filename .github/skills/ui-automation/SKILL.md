---
name: ui-automation
description: "Write and run Playwright UI tests for the Todo web page (tests/e2e/task-ui.spec.js), and check the UI for safe HTML rendering. Used by sdlc-implementation for UI changes and by sdlc-verification to run the suite."
user-invocable: false
---

# UI automation

The UI is static files in `todo-app/src/main/resources/static/` (`index.html`, `app.js`, `styles.css`). Tests are in `tests/e2e/task-ui.spec.js`, run by `scripts/test-e2e.ps1` after `scripts/build.ps1`.

## Writing a test

1. Start from a clean state: delete all tasks through the API in `beforeEach`, as the existing spec does.
2. Locate elements the way a user finds them: by role, label or visible text first, then by the existing ids and classes (`#title`, `#priority`, `#submit-btn`, `.task`, `.task.done`, `p-HIGH`). Do not use positional selectors such as `nth(3)` unless order is the thing being tested.
3. Wait on the page state with `expect(...)` auto-waiting. Never `waitForTimeout`.
4. One behavior per test, named like the scenario in `tests/features/task-management.feature`.
5. Cover the user path and one failure path (for example an empty title shows the error and adds nothing).

## Safe rendering check

Every user-entered value (title, description, search text) must be escaped before it goes into HTML. When the UI changes:

- Read `app.js` and confirm values reach the page through the existing escape helper or `textContent`, never through `innerHTML` with raw input.
- Add or keep a test that creates a task titled `<img src=x onerror=alert(1)>` and expects the text to show literally and no element to be injected.

## Running

`scripts/build.ps1` builds the jar, then `scripts/test-e2e.ps1` starts it on port 8081 with an in-memory database and runs Chromium. Report the exact pass and fail counts. If the browser or `npm install` cannot run, report the suite as not run; do not fake a result.
