---
name: api-testing
description: "Test the REST API of the Todo app: JUnit HTTP tests in todo-app and Playwright request tests in tests/e2e, with the checks every endpoint needs. Used by sdlc-implementation to write API tests and by sdlc-verification to run them and verify criteria."
user-invocable: false
---

# API testing

## Where the tests live

- `todo-app/src/test/java/com/capstone/todo/controller/`: `@SpringBootTest(webEnvironment = RANDOM_PORT)` with the JDK `HttpClient` (see `TaskApiTest`). Run: `cd todo-app && ./mvnw --batch-mode test`.
- `tests/e2e/task-api.spec.js`: Playwright `request` fixture against the jar on port 8081 with an in-memory database. Run: `scripts/build.ps1`, then `scripts/test-e2e.ps1`.

## What to check for each endpoint you add or change

1. **Success:** status code, `Content-Type`, and the fields that matter in the body, not just "200".
2. **Validation:** every constraint on the request, one case each; expect 400 with `fieldErrors[]` naming the field.
3. **Not found:** unknown id gives 404 with `{status, error, message}`.
4. **Bad parameters:** wrong type, out-of-range or missing query parameter gives the documented error, never a 500.
5. **Filters and ordering:** filters combine with AND; the order is due date (nulls last), then id. Assert on order with at least three items.
6. **Side effects:** after a POST, PUT or DELETE, GET the resource again and check it.
7. **No leakage:** the error body has no stack trace, class name or SQL.

## Rules

- Each test sets up and cleans its own data (the Playwright specs clear all tasks in `beforeEach`). Tests must pass in any order.
- Assert on values, not on `contains` of a whole body, when the field is known.
- Use a fixed `Clock` or relative dates; never a hard-coded calendar date that will pass or fail by the day.
- To check by hand in verification, call the running app on `localhost` only, and stop only the process you started. Report commands and real counts; never invent output.
