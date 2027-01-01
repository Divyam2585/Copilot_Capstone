# 07 Verification: US-109

Story: US-109, `GET /api/tasks/count` (Jira KAN-5). Run: `20270101-150903-us-109`.

## Checks run

All commands were run by me on 2027-01-01 (Windows, PowerShell).

| # | Command | Result |
|---|---------|--------|
| 1 | `cd todo-app; .\mvnw.cmd -B test` | `Tests run: 93, Failures: 0, Errors: 0, Skipped: 0`, BUILD SUCCESS, exit 0. Per class: `RecentTasksApiTest` 36, `TaskApiTest` 5, `TaskCountApiTest` 11, `RecentTasksServiceTest` 30, `TaskServiceTest` 10, `TodoAppApplicationTests` 1. |
| 2 | `.\scripts\build.ps1` | The same 93 tests pass. BUILD SUCCESS, exit 0. It built `todo-app-0.0.1-SNAPSHOT.jar` (56752078 bytes). |
| 3 | `.\scripts\test-e2e.ps1` | `14 passed (12.0s)`, exit 0. The new test is `S6 count › Count covers open and completed tasks` (`task-api.spec.js:86`). The 4 UI tests and the other 9 API tests pass. |
| 4 | Jar on port 8081 with an empty in-memory H2 (`--spring.datasource.url=jdbc:h2:mem:verif0`), GET calls only. PID 15048, stopped afterwards. | See AC-2. |
| 5 | Jar on port 8081 with in-memory H2 (`jdbc:h2:mem:verif1`) and `db/seed.sql` loaded, GET calls only. PID 29136, stopped afterwards. | See AC-1, AC-4 and AC-6. |

Cleanup after the manual runs:
- Both processes are gone, and port 8081 is free.
- `todo-app/data` does not exist (`Test-Path` is `False`).
- `git status --short` shows only the story's expected changes: 6 modified files, 2 new source files and the run folder.

## Acceptance criteria

| AC | Status | Evidence |
|----|--------|----------|
| AC-1 | Met | On the seeded instance (2 open and 1 completed task, confirmed by `/api/tasks/stats`: `total 3, completed 1, pending 2`), `GET /api/tasks/count` returned 200 and `{"total":3}` with `Content-Type: application/json`. The completed task is included. Automated: `TaskCountApiTest.totalCountsCompletedAndOpenTasks`, `TaskServiceTest.countIncludesCompletedAndOpenTasks` and the Playwright `S6 count` test (expects `{ total: 2 }`) all pass in runs 1 to 3. |
| AC-2 | Met | On the empty instance, `GET /api/tasks/count` returned 200 and `{"total":0}`. `/api/tasks` returned `[]`. Automated: `TaskCountApiTest.emptyStoreReturnsZero` and `TaskServiceTest.countIsZeroOnEmptyStore` pass. |
| AC-3 | Met (automated only) | `TaskCountApiTest.totalFollowsCreateAndDelete` and `TaskServiceTest.countFollowsCreateAndDelete` pass. I did not observe create and delete on the running app, because POST and DELETE are not read-only and were out of the allowed calls. |
| AC-4 | Met | Live GETs on the seeded instance: `/api/tasks/stats` 200, `/api/tasks/recent` 200 with 3 tasks, `/api/tasks/1` 200 with the task. `/api/tasks/abc` returns 400, the existing type-mismatch behavior. `/count` returned 200, so it is not handled as `/{id}`. All 79 pre-existing JUnit tests and 13 pre-existing Playwright tests pass with no edits, as does `TaskCountApiTest.existingEndpointsAreUnchanged`. `git status` shows `TaskController` and `TaskService` modified; the review found only added mappings. |
| AC-5 | Met | `TaskCountApiTest` (11 tests) and `TaskServiceTest` (3 new cases) pass. They cover mixed completed and open tasks, empty, create and delete, and `countIsNotHandledAsTaskId`. The last one is a test, not only a live call. |
| AC-6 | Met | `README.md:53` has the API table row for `GET /api/tasks/count`, with the single-user note. `README.md:100-104` has the example `{"total":3}`. My live call on the seeded instance returned exactly `{"total":3}` (see the check below). |

### Checks beyond the ACs

- **FR-5 (query parameters ignored):** `?completed=true&limit=x` returned `{"total":3}` on the seeded instance and `{"total":0}` on the empty one. `?completed=false` also returned `{"total":3}`. An applied filter would have changed the number.
- **README example:** `README.md:100-104` says the example was captured with the three `db/seed.sql` sample tasks loaded. My real response with that seed was byte-identical: `{"total":3}`.
- **Counts in README and CHANGELOG:**
  - `README.md:31` says 93 JUnit tests and `README.md:32` says 14 Playwright tests. My runs report 93 and 14.
  - `CHANGELOG.md:7` says "79 to 93" and "13 to 14", and `TaskCountApiTest` has 11 tests. My runs match all of these.
  - 79 + 3 + 11 = 93.

## Documentation quality

- README and CHANGELOG agree with each other and with the runs on the endpoint contract, example and test counts.
- No stale counts (79 or 13) are left in the README build lines. I checked only the lines that mention counts.
- Low, advisory (same as review F-1): `CHANGELOG.md:6` states 405 for POST and PATCH and 400 for PUT and DELETE on `/api/tasks/count`. I did not test these codes at runtime, because the calls are not read-only. The tests assert only "not 2xx". Approved decision D-1 accepted this.

## Secret scan

Searched the changed and new files for `password`, `secret`, `token`, `api key`, `BEGIN RSA/PRIVATE` and `AKIA`: CHANGELOG, README, the Playwright spec and the Java main and test sources under `com/capstone/todo`. No matches. I read no `.env*` file.

## Gaps

- Create and delete on the running app (AC-3), and the codes for POST, PUT, PATCH and DELETE on `/count`, were not observed live. They are covered only by the automated tests, which pass.
- `.\scripts\test-hooks.ps1` was not run. No hook or pipeline file changed, so this is not relevant to the change.
- The Playwright `beforeEach(clearTasks)` hook (`task-api.spec.js:14-16`) was read and confirmed. It gives a clean store for the new test.
- Review findings F-1 to F-3 were accepted as advisory. I did not re-check them beyond the points above.
- No failures and no skipped tests in any check.

## Verdict

**Ready.** AC-1 to AC-6 are met, 93 of 93 JUnit and 14 of 14 Playwright tests pass, the README example matches a real response, and the stated test counts match my runs. Nothing was edited or committed, and no publish step was taken.
