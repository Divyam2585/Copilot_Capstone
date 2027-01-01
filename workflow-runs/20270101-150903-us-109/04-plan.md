# 04 Implementation plan: US-109

Story: US-109, `GET /api/tasks/count` (Jira KAN-5). Run: `20270101-150903-us-109`.

Decisions applied from `state.json`:
- **A-1 to A-4:** accepted.
- **D-1:** the contract note for other methods on `/count` is corrected. POST and PATCH return 405. PUT and DELETE return 400, because they match `/{id}` with `id="count"` and `GlobalExceptionHandler` maps the type mismatch to 400. This is the framework default, so there is no code change. Tests assert at most "not 2xx".
- **D-2:** one count check is added to `tests/e2e/task-api.spec.js`.
- **D-3:** F-2 to F-5 are plan requirements. They appear in T2, T3 and T5 below.

## Tasks

| Field | T1: Count endpoint |
|-------|--------------------|
| ID | US-109-T1 |
| Priority | High |
| Depends on | none |
| Files | Create `todo-app/src/main/java/com/capstone/todo/dto/TaskCount.java`. Change `.../service/TaskService.java` and `.../controller/TaskController.java`. |
| Done when | `record TaskCount(long total)` exists, in the style of `TaskStats`. `TaskService.count()` is `@Transactional(readOnly = true)` and returns `new TaskCount(repository.count())`. `TaskController` has `@GetMapping("/count") public TaskCount count()` with no `@RequestParam`. It sits next to `/stats` and `/recent`, and existing mappings are untouched. `TaskRepository`, schema and `pom.xml` are unchanged. `.\mvnw.cmd -B test` compiles and the existing 79 tests still pass. |
| Test approach | Proven by T2, T3 and T4. The compile and the existing suite serve as the smoke check. |
| Status | Not started |

| Field | T2: Service tests for `count()` |
|-------|---------------------------------|
| ID | US-109-T2 |
| Priority | High |
| Depends on | T1 |
| Files | Change `todo-app/src/test/java/com/capstone/todo/service/TaskServiceTest.java`. |
| Done when | `TaskServiceTest` has new cases that use the real repository and the existing `@BeforeEach clean()` (`repository.deleteAll()`). There is no mock-based class (F-5). The cases below pass. |
| Test approach | JUnit with `@SpringBootTest` and `@Autowired TaskService`, using the existing `create(...)` helper. |
| Status | Not started |

T2 cases:

| Case | Layer | AC |
|------|-------|----|
| Count is 0 on an empty store | Unit | AC-2, AC-5 |
| Count includes completed and open tasks (for example 2 open and 1 completed gives 3) | Unit | AC-1, AC-5 |
| Count goes up by 1 after `create` and down by 1 after `delete` | Unit | AC-3, AC-5 |

| Field | T3: API test class `TaskCountApiTest` |
|-------|----------------------------------------|
| ID | US-109-T3 |
| Priority | High |
| Depends on | T1 |
| Files | Create `todo-app/src/test/java/com/capstone/todo/controller/TaskCountApiTest.java`. |
| Done when | The class uses exactly `@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT)`, so the cached context is reused. It uses the JDK `HttpClient` and `JsonMapper`, as `RecentTasksApiTest` does. It calls `repository.deleteAll()` in both `@BeforeEach` and `@AfterEach` (F-3), so absolute totals are safe. Each test sets up its own data. Every case below passes. |
| Test approach | JUnit API test. Assertions are on status, the `total` value and the JSON type, never on `contains` of the whole body. |
| Status | Not started |

T3 cases:

| # | Case | Preconditions and action | Expected | AC |
|---|------|--------------------------|----------|----|
| 1 | Total counts completed and open tasks | Create 2 open and 1 completed task. `GET /api/tasks/count`. | 200, `total` = 3 | AC-1, AC-5 |
| 2 | Empty store returns zero | No tasks. `GET /api/tasks/count`. | 200, `total` = 0 | AC-2, AC-5 |
| 3 | Total follows create and delete | In one test: GET gives n. POST a task, then GET gives n+1. DELETE that task, then GET gives n. | Each step matches. The whole sequence is in one test (F-3). | AC-3, AC-5 |
| 4a | `/count` is not handled as `/{id}` | One task exists. `GET /api/tasks/count`. | 200, body has a `total` field, has no `id` or `title` field, and is not a 400 or 404. | AC-4, AC-5, FR-4 |
| 4b | Query parameters are ignored | Create at least 1 completed and 1 open task (for example 2 open, 1 completed). Get the unfiltered total first. Then `GET /api/tasks/count?completed=true&limit=x`. | 200, and `total` equals the unfiltered total (3, not 1), so an applied filter would change the number (F-2). | AC-5, FR-5 |
| 5 | `total` is a JSON integer | Create one task. `GET /api/tasks/count`. | `total` is integral (`isIntegralNumber()`) and not a string. | A-4, NFR-1 |
| 6 | Existing endpoints are unchanged | Create 2 tasks. Call `/count`, `/stats` and `/recent`. | `/count.total` equals `/stats.total`. `/stats` and `/recent` return 200. | AC-4 |
| 7 | Other methods are not successful | POST, PUT, PATCH and DELETE on `/api/tasks/count` with a minimal body. | The status is not 2xx. No specific code is asserted (D-1, A-3). No task is created or deleted. | AC-4, A-3 |

| Field | T4: Playwright API check |
|-------|--------------------------|
| ID | US-109-T4 |
| Priority | Medium |
| Depends on | T1 |
| Files | Change `tests/e2e/task-api.spec.js`. |
| Done when | One new test, for example in a new `S6 count` block. It posts one open and one completed task, calls `GET /api/tasks/count`, and expects status 200 and `{ total: 2 }`. The file's existing `beforeEach(clearTasks)` gives a clean store. The existing tests are unchanged. |
| Test approach | Playwright `request` fixture. Run with `scripts/build.ps1`, then `scripts/test-e2e.ps1`. |
| Status | Not started |

| Field | T5: README and changelog |
|-------|--------------------------|
| ID | US-109-T5 |
| Priority | Medium |
| Depends on | T1, and T2 to T4 for the final test counts |
| Files | Change `README.md` and `CHANGELOG.md`. |
| Done when | (a) The API table has a `GET /api/tasks/count` row: no parameters (any are ignored), 200 `{"total": n}`, counts all tasks. (b) A JSON example for `/count` sits after the `/recent` example. It is captured from the running app with a real value (F-4), not written by hand. Use read-only GET calls against a locally started app, for example `.\scripts\run.ps1` on port 8080, or the jar on port 8081. Stop only the process you started. (c) A note next to the row says the app is single-user, and the count covers all tasks with no per-owner scoping (A-1). (d) The test counts in the README build and test lines (79 JUnit, 13 Playwright) are updated to the counts reported by the runs in T6. (e) `CHANGELOG.md` has one entry for US-109. |
| Test approach | Manual check. Compare the README example with a real `curl` or `Invoke-RestMethod` response, and compare the counts with the T6 reports. |
| Status | Not started |

| Field | T6: Full regression and verification |
|-------|--------------------------------------|
| ID | US-109-T6 |
| Priority | High |
| Depends on | T2, T3, T4 |
| Files | none (the run is recorded in `07-verification.md` by the verification phase) |
| Done when | `cd todo-app; .\mvnw.cmd -B test` passes with the new tests and all existing tests. `.\scripts\build.ps1` then `.\scripts\test-e2e.ps1` pass with the new Playwright test. Exact commands and counts are reported. `TaskApiTest`, `RecentTasksApiTest` and the existing service tests pass unchanged (AC-4). |
| Test approach | Run the suites. If a suite cannot run, report it as not run. |
| Status | Not started |

| Field | T7: Code review and verification gate |
|-------|---------------------------------------|
| ID | US-109-T7 |
| Priority | Medium |
| Depends on | T1 to T6 |
| Files | none |
| Done when | The code review checks layering (`TaskController` → `TaskService` → `TaskRepository`), that `count()` has no `@RequestParam`, that the `TaskCount` field is `long`, and that no schema or dependency changed. It also checks the test cleanup hooks and that the README matches the behavior. Security is rechecked with the security-scanning skill: no new input, secrets or injection path. |
| Test approach | Review of the diff, plus the T6 results. |
| Status | Not started |

## Test strategy (AC mapping)

| AC | Tests |
|----|-------|
| AC-1 | T2 (open and completed), T3 case 1, T4 |
| AC-2 | T2 (empty), T3 case 2 |
| AC-3 | T2 (create and delete), T3 case 3 |
| AC-4 | T3 cases 4a, 6 and 7, and the unchanged existing suites in T6 |
| AC-5 | T2 and T3 together cover the four required cases: mixed, empty, create and delete, and not `/{id}` |
| AC-6 | T5 (manual check of the README row, example and note) |
| FR-5, A-4, NFR-1 | T3 cases 4b and 5 |

## Dependencies and risks

Order: T1, then T2, T3 and T4 (independent of each other), then T5, T6 and T7. T5 needs T2 to T4 only for the final test counts. The README text and the captured example need only T1.

| Risk | Mitigation |
|------|------------|
| Data leaking between API test classes that share one H2 file and one cached context | `repository.deleteAll()` in both `@BeforeEach` and `@AfterEach` in `TaskCountApiTest`, as in `RecentTasksApiTest`. The create and delete step is one test. |
| Route precedence is assumed from Spring MVC, not from a project test | T3 case 4a asserts it directly. `/stats` and `/recent` already use the same pattern. |
| Test 4b proves nothing if all tasks have the same state | The precondition requires at least one completed and one open task, and compares with the unfiltered total. |
| T3 case 7 depends on framework defaults (405 for POST and PATCH, 400 for PUT and DELETE) | Assert only "not 2xx". Do not assert a specific code (D-1). |
| The README example could be copied from memory instead of the app | T5 requires a capture from the running app, with read-only GETs only. |
| The test counts in the README go stale | T5(d) updates them from the T6 run results. |

## Decisions needed from the human

None. A-1 to A-4 and D-1 to D-3 are approved.

Blocked tasks: none.
