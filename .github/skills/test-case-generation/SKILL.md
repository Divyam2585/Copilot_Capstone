---
name: test-case-generation
description: "Derive test cases from acceptance criteria and write or run them at the right layer: JUnit, API and Playwright UI tests. Used by sdlc-planning to define test approaches, by sdlc-implementation to write tests, and by sdlc-verification to run them."
user-invocable: false
---

# Test case generation

## Procedure

1. List the approved acceptance criteria (`AC1`...). Every test case names the AC it proves. An AC with no test is a gap; report it.
2. For each AC derive cases from these categories, keeping only the ones that can fail:
   - **Normal path:** the example in the story.
   - **Validation:** blank, null, too long, wrong type, unknown enum value, malformed date.
   - **Boundaries:** 0, 1, max, max + 1, negative, empty list, ties in ordering, today / yesterday / tomorrow.
   - **Error shape:** unknown id gives 404; bad input gives 400; both use `{status, error, message, fieldErrors[]}`.
   - **Combination:** filters combine with AND; sort is due date (nulls last), then id.
   - **Regression:** one case proving an existing behavior next to the change still works.
3. Write each case as: name, preconditions, action, expected result (status code and the field that matters), and the AC it covers. Expected results must be observable values, never "works correctly".
4. Pick the lowest layer that can prove it:

   | Layer | Where | Use for |
   |---|---|---|
   | Unit | `todo-app/src/test/java/.../service` | rules and calculations, with a fixed `Clock` |
   | API | `todo-app/src/test/java/.../controller` and `tests/e2e/task-api.spec.js` | status codes, JSON shape, validation |
   | Scenario | `tests/features/task-management.feature` | the business wording of each AC (Given/When/Then) |
   | UI | `tests/e2e/task-ui.spec.js` | what the user sees and clicks |

5. Tests must not depend on each other or on leftover data: clear tasks first, use fixed dates or a fixed clock, and never assert on today's date by hand-computed string.
6. Name cases after the behavior ("Reject a task with a blank title"), not the method.

## Output rules

- In a plan, give each task a short list of cases (name, layer, AC). In an implementation, write the code.
- Do not invent cases for behavior the story excludes. Note any AC you could not make testable.

## API tests

- Java: `@SpringBootTest(webEnvironment = RANDOM_PORT)` with the JDK `HttpClient` (see `TaskApiTest`). Playwright: the `request` fixture in `tests/e2e/task-api.spec.js`.
- For each endpoint check: success (status, content type, the fields that matter), one case per validation rule (400 with `fieldErrors[]`), unknown id (404), bad parameters (never a 500), filters and order with at least three items, a GET after each write, and no stack trace or SQL in an error body.
- Assert on values, not on `contains` of a whole body.

## UI tests

- `tests/e2e/task-ui.spec.js`. Clear tasks through the API in `beforeEach`. Find elements by role, label or text first, then the existing ids and classes. Rely on `expect(...)` auto-waiting, never `waitForTimeout`.
- Cover the user path and one failure path. Keep a test that creates a task titled `<img src=x onerror=alert(1)>` and expects the text to show literally.

## Running

- Java: `cd todo-app && ./mvnw --batch-mode test` (PowerShell: `.\mvnw.cmd -B test`).
- Playwright: `scripts/build.ps1`, then `scripts/test-e2e.ps1` (jar on port 8081, in-memory database).
- Report exact commands and counts. If a suite cannot run, report it as not run; never invent output. To check by hand, call the app on `localhost` only and stop only the process you started.
