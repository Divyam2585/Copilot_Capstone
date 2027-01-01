# 05 Implementation: US-109

Story: US-109, `GET /api/tasks/count` (Jira KAN-5). Run: `20270101-150903-us-109`.

## Tasks done

| Task | Status | Evidence |
|------|--------|----------|
| US-109-T1 Count endpoint | Done | `TaskCount` record, `TaskService.count()` and the `GET /count` route exist. `.\mvnw.cmd -B test` compiles and the existing 79 tests pass (93 total with the new ones). |
| US-109-T2 Service tests | Done | 3 new cases in `TaskServiceTest`, which now has 10 tests, all passing. They use the real repository and the existing `clean()`. |
| US-109-T3 `TaskCountApiTest` | Done | 11 tests, all passing. Cases 1, 2, 3, 4a, 4b, 5 and 6 are one test each. Case 7 is a parameterized test over POST, PUT, PATCH and DELETE, which gives 4 runs. |
| US-109-T4 Playwright check | Done | New `S6 count` test passes in a run of 14 tests. |
| US-109-T5 README and CHANGELOG | Done | The README has the API row with the single-user note (a) and the test counts 93 and 14 (d). The example (b) was captured from the running app. The CHANGELOG has the US-109 entry (e). |

T6 and T7 are later phases and were not done as tasks. The full suites in T6 were run to get real counts (see Tests).

## Files changed

- `todo-app/src/main/java/com/capstone/todo/dto/TaskCount.java` (new): `record TaskCount(long total)`.
- `todo-app/src/main/java/com/capstone/todo/service/TaskService.java`: `count()` is `@Transactional(readOnly = true)` and returns `new TaskCount(repository.count())`.
- `todo-app/src/main/java/com/capstone/todo/controller/TaskController.java`: `@GetMapping("/count") count()` with no `@RequestParam`, placed after `/recent` and before `/{id}`. Existing mappings are untouched.
- `todo-app/src/test/java/com/capstone/todo/service/TaskServiceTest.java`: three cases: empty store gives 0, mixed completed and open gives 3, and create then delete moves the count by 1.
- `todo-app/src/test/java/com/capstone/todo/controller/TaskCountApiTest.java` (new): `@SpringBootTest(webEnvironment = RANDOM_PORT)`, JDK `HttpClient` and `JsonMapper`, and `deleteAll()` in `@BeforeEach` and `@AfterEach`.
  - Case 4b compares the unfiltered total of 3 with `?completed=true&limit=x`.
  - Case 5 asserts `isIntegralNumber()`.
  - Case 7 asserts only "not 2xx" and that the repository count is still 1.
- `tests/e2e/task-api.spec.js`: new `test.describe('S6 count', ...)` with one test. It posts one open and one completed task, calls `GET /api/tasks/count`, and expects 200 and `{ total: 2 }`.
- `README.md`: API table row, example after the `/recent` example, and the test counts in the build lines (79 to 93, 13 to 14).
- `CHANGELOG.md`: US-109 entry (KAN-5) above the existing entries.

`TaskRepository`, schema, `pom.xml`, the UI, `GlobalExceptionHandler` and everything under `workflow-runs/` and `.github/` are unchanged.

## Tests

- `cd todo-app; .\mvnw.cmd -B test`: `Tests run: 93, Failures: 0, Errors: 0, Skipped: 0`, BUILD SUCCESS.
  - `RecentTasksApiTest` 36, `TaskApiTest` 5, `TaskCountApiTest` 11.
  - `RecentTasksServiceTest` 30, `TaskServiceTest` 10, `TodoAppApplicationTests` 1.
  - The pre-existing 79 tests pass unchanged. 79 + 3 + 11 = 93.
  - The terminal reported exit code 1 for this command because its output was piped through `Select-String`. The Maven result is BUILD SUCCESS.
- `.\scripts\build.ps1`: BUILD SUCCESS, the same 93 tests pass, and it built `todo-app-0.0.1-SNAPSHOT.jar` (56752078 bytes). Exit code 0.
  - My first run piped the script through `2>&1`. The JVM "Sharing is only supported for boot loader classes" warning on stderr then aborted the script under `$ErrorActionPreference = 'Stop'`. Run without the redirect, it passes.
- `.\scripts\test-e2e.ps1`: `14 passed (17.1s)`, exit code 0. The count test is `S6 count › Count covers open and completed tasks`. The existing 13 pass unchanged.
- README example capture:
  - I started the jar on port 8081 with an in-memory H2 database and `db/seed.sql` loaded through `--spring.sql.init.*` and `--spring.jpa.defer-datasource-initialization=true`. This kept `todo-app/data/` from being created.
  - I made only GET calls.
  - `GET /api/tasks/count` returned `{"total":3}`. `GET /api/tasks/count?completed=true&limit=x` also returned `{"total":3}`. `GET /api/tasks` returned 3 tasks.
  - I stopped only the process I started (PID 28464), confirmed port 8081 was free, and deleted the temp logs.

## Deviations from the plan

- The new Playwright block is named `S6 count`. The existing UI block is also named `S6 web UI`, so the prefix repeats. The plan allowed "for example" for the name, and I left the existing block unchanged.
- The README example is a single line, `{"total":3}`, as the app returns it. It is not pretty-printed like the `/recent` example.

## Open issues

- The CHANGELOG states 405 for POST and PATCH and 400 for PUT and DELETE on `/api/tasks/count`, taken from decision D-1. The tests deliberately assert only "not 2xx", so those exact codes are not checked by a test.
- Not run here: `.\scripts\test-hooks.ps1`, because no hook or pipeline file changed. T6 (regression verification) and T7 (code review and security recheck) are left to their phases.
- Nothing was committed, pushed or opened as a PR.
