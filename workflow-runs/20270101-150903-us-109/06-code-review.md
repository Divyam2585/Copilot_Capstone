# 06 Code review: US-109

Story: US-109, `GET /api/tasks/count` (Jira KAN-5). Run: `20270101-150903-us-109`. Round 1.

## Scope reviewed

- **Diff and files inspected.**
  - `git status --short` and `git diff` for the tracked changes: `CHANGELOG.md`, `README.md`, `tests/e2e/task-api.spec.js`, `TaskController.java`, `TaskService.java` and `TaskServiceTest.java`.
  - The untracked `TaskCount.java` and `TaskCountApiTest.java`, read in full.
  - `TaskController.java` mappings and the `TaskServiceTest` setup (`clean()`, `create(...)`), read by search.
- **Artifacts compared:** `01-requirements.md`, `03-design-review.md`, `04-plan.md` and `05-implementation.md`. `02-architecture.md` was not re-read. Its decisions reached me through the design review and the plan.
- **Decisions applied:** A-1 to A-4, D-1 (POST and PATCH 405, PUT and DELETE 400, tests assert at most "not 2xx"), D-2 (one Playwright check), D-3 (F-2 to F-5 as plan requirements).
- **Not done:** I ran no build or tests. The test counts below come from `05-implementation.md` and are not confirmed by me.

## Acceptance criteria check

| AC | Result | Evidence |
|----|--------|----------|
| AC-1 | Met (by reading) | `TaskController.java:51-54` calls `TaskService.count()` (`TaskService.java:118-121`), which returns `new TaskCount(repository.count())`. `TaskCount` is `record TaskCount(long total)`. `repository.count()` counts every row, so completed tasks are included. Tests: `TaskCountApiTest.totalCountsCompletedAndOpenTasks`, `TaskServiceTest.countIncludesCompletedAndOpenTasks`, and the Playwright `S6 count` test. |
| AC-2 | Met | `TaskCountApiTest.emptyStoreReturnsZero`, `TaskServiceTest.countIsZeroOnEmptyStore`. |
| AC-3 | Met | `TaskCountApiTest.totalFollowsCreateAndDelete` does the whole create then delete sequence in one test, as F-3 required. `TaskServiceTest.countFollowsCreateAndDelete` covers the service. The count is computed per request (A-2). |
| AC-4 | Met (by reading) | The diff only adds a `/count` mapping between `/recent` and `/{id}`. No existing mapping or method is edited. `TaskCountApiTest.existingEndpointsAreUnchanged` checks `/stats` and `/recent`. The pre-existing 79 tests are reported as passing unchanged. |
| AC-5 | Met | The four required cases exist: mixed (`totalCountsCompletedAndOpenTasks`), empty, create and delete, and not `/{id}` (`countIsNotHandledAsTaskId`). |
| AC-6 | Met | README has the API table row (line 53), a single-user note (A-1) and an example after the `/recent` example. The example is a real capture of `{"total":3}` according to `05-implementation.md`. The test counts in the README and the CHANGELOG are consistent with the reported 93 and 14. |

## Decision checks

| Decision | Result |
|----------|--------|
| A-1 | The single-user note is in the README row. |
| A-2 | Not cached. `count()` goes straight to the repository. |
| A-3 and D-1 | The code adds no handler for other methods. `otherMethodsAreNotSuccessful` asserts only "not 2xx" and that the repository count is unchanged. |
| A-4 | `long` field. `totalIsAJsonInteger` asserts `isIntegralNumber()` and not a string. |
| D-2 | One Playwright test, in a new `S6 count` block. |
| D-3 / F-2 | `queryParametersAreIgnored` compares the unfiltered total of 3 with the `?completed=true&limit=x` total. With 2 open and 1 completed task, an applied filter would give a different number. |
| D-3 / F-3 | `repository.deleteAll()` in both `@BeforeEach` and `@AfterEach`. The class uses exactly `@SpringBootTest(webEnvironment = RANDOM_PORT)`. |
| D-3 / F-4 | The README example was captured from the running app. The single-user note is in the README row. |
| D-3 / F-5 | Service tests use the real repository and the existing `clean()`. There is no mock class. |

## Findings

| ID | Severity | Blocking? | Location | Issue | Evidence | Suggested fix | Confidence |
|----|----------|-----------|----------|-------|----------|---------------|------------|
| F-1 | Low | Advisory | `CHANGELOG.md:7` | The CHANGELOG states exact codes (405 for POST and PATCH, 400 for PUT and DELETE) for other methods on `/api/tasks/count`. No test asserts those codes, as D-1 intends. They rest on the framework default and the `/{id}` mappings at `TaskController.java:67` and `TaskController.java:77`. | `TaskCountApiTest.otherMethodsAreNotSuccessful` asserts only "not 2xx". The change to `GlobalExceptionHandler` is none. `05-implementation.md` lists this under open issues. | Keep as is, or reword to "framework default error (not a success)". This is a documentation choice, not a defect. | Confirmed for the test, question for the runtime codes (I did not run the app). |
| F-2 | Low | Advisory | `TaskCountApiTest.java:27-30` | The class comment runs to two lines and repeats what the annotation shows. It is copied from `RecentTasksApiTest`, which has a longer comment because of its native-SQL timestamps. The repo guideline asks for one short line only for what the code cannot show. | `TaskCountApiTest.java:27-30` vs `RecentTasksApiTest.java:37-41`. | Shorten to one line, or drop the "exactly ... cached context" sentence if the team considers the annotation self-explanatory. The cached-context reuse point is a real constraint, so one line is enough. | Confirmed. Style only. |
| F-3 | Low | Advisory | `TaskCountApiTest.java:122-129` | `countIsNotHandledAsTaskId` and `totalIsAJsonInteger` each make one HTTP call that another test in the class already makes (`totalCountsCompletedAndOpenTasks`, `emptyStoreReturnsZero`). They assert different things (no `id` or `title` field, integer type), so they are not duplicates. They also cost two more context-backed requests. | Same class. The plan (T3 cases 4a and 5) asked for them as separate cases. | None needed. They follow the plan. | Confirmed. Noted only for completeness. |

No blocking findings.

## What I checked and found nothing

- **Layering:** `TaskController` → `TaskService` → `repository.count()`. The controller does not touch the repository.
- **Route order and precedence:** the literal `/count` is declared before `/{id}`. Spring MVC also prefers the literal pattern, and `/stats` and `/recent` use the same pattern.
- **Query parameters:** `count()` declares no `@RequestParam`, so any parameter is ignored (FR-5).
- **Types:** `TaskCount` uses `long`, as `TaskStats` does. `repository.count()` returns `long`, so there is no narrowing.
- **Transactions:** `@Transactional(readOnly = true)` matches `stats()` and `recent()`.
- **Scope:** no change to `TaskRepository`, schema, `pom.xml`, the UI or `GlobalExceptionHandler`. No new dependency.
- **Security:** no new input, no secret, no SQL written, no HTML output, no logging. The endpoint returns only a row count and is as open as the other endpoints (NFR-4). No `.env*` file was read. I found no secrets in the diff.
- **Test quality:** assertions check the status, the numeric `total` and the type, not `contains` on the whole body. Both success and failure paths are covered (non-2xx for other methods, with no task created or deleted). The Playwright test relies on the file's existing `beforeEach(clearTasks)` for a clean store; I read only the diff, not the top of the spec file, so I did not confirm that hook.
- **Documentation:** README row, example and test counts match the behavior described in `05-implementation.md`. The CHANGELOG entry matches the diff.

## Could not verify

- That the 93 JUnit and 14 Playwright tests pass. I did not run them.
- The README example value `{"total":3}`, and the runtime codes for POST, PUT, PATCH and DELETE on `/count`. Both come from `05-implementation.md` and decision D-1, not from my own run.
- Line numbers in `TaskCountApiTest.java` (F-2, F-3) are approximate. I read the file without line numbers, so check them before quoting.

## Verdict

**Pass.** Every acceptance criterion is met by the code and tests I read, and the approved decisions are applied. There are no blocking findings, and F-1 to F-3 are advisory. Independent verification of the test results is left to phase 7.
