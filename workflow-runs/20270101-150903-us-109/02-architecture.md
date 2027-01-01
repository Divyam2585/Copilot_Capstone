# 02 Architecture: US-109

## Overview
Add a read-only `GET /api/tasks/count` that returns `{"total": n}`, where `n` is the number of all stored tasks. The change follows the existing `TaskController` → `TaskService` → `TaskRepository` layering and the `/stats` and `/recent` endpoints. The count is computed with the Spring Data `count()` that `TaskRepository` already inherits from `JpaRepository`, so it issues a `SELECT COUNT(*)` and loads no rows. A new `TaskCount` record DTO carries the response. The route is a literal path, so Spring MVC prefers it over `/{id}` and it needs no change to the existing mappings.

Approved assumptions: A-1 (all rows, no per-owner scoping), A-2 (computed per request, no cache), A-3 (GET only), A-4 (`total` is a JSON integer).

## Components
| Component | File | Responsibility | Change |
|-----------|------|----------------|--------|
| `TaskCount` (new) | `todo-app/src/main/java/com/capstone/todo/dto/TaskCount.java` | Response body for the count | New `record TaskCount(long total)`, in the style of `TaskStats`. Jackson writes it as `{"total": n}`, a JSON number (A-4, NFR-1). |
| `TaskController` | `.../controller/TaskController.java` | Map HTTP to service calls | Add `@GetMapping("/count") public TaskCount count()` that calls `service.count()`. It declares no `@RequestParam`, so query parameters are ignored (FR-5). |
| `TaskService` | `.../service/TaskService.java` | Application rules | Add `@Transactional(readOnly = true) public TaskCount count()` that returns `new TaskCount(repository.count())`. |
| `TaskRepository` | `.../repository/TaskRepository.java` | JPA access | No change. It uses the inherited `count()`. |
| `GlobalExceptionHandler` | `.../exception/GlobalExceptionHandler.java` | Error mapping | No change. |
| Tests | `todo-app/src/test/java/com/capstone/todo/...` | Coverage | New API test class and a small service test, see Error handling, security and testability. |
| `README.md` | `README.md` | Docs | Add a `GET /api/tasks/count` row to the API table (line 50 to 57 area) and an example response (AC-6). |

Not changed: schema, `pom.xml`, static UI (out of scope), other endpoints.

## Interfaces and data flow
Contract:

| Item | Value |
|------|-------|
| Request | `GET /api/tasks/count`, no body, no parameters. Query parameters such as `?completed=true` or `?limit=x` are ignored. |
| Response 200 | `Content-Type: application/json`, body `{"total": 3}`. `total` is a non-negative integer and counts completed and open tasks. |
| Empty store | 200 `{"total": 0}` |
| Other methods on `/count` | Framework default (A-3). Today Spring returns 405 for a method that is mapped on a sibling path. No custom handling is added. |

```mermaid
sequenceDiagram
    Client->>TaskController: GET /api/tasks/count
    TaskController->>TaskService: count()
    TaskService->>TaskRepository: count()
    TaskRepository->>H2: SELECT COUNT(*) FROM tasks
    TaskService-->>TaskController: TaskCount(total)
    TaskController-->>Client: 200 {"total": n}
```

Routing: `/count` (a literal pattern) and `/{id}` (a variable pattern) both match `GET /api/tasks/count`. Spring MVC ranks the literal pattern as more specific, so `count()` handles it. `get(Long id)` is never reached for this path, so there is no `MethodArgumentTypeMismatchException` and no 400. `/stats` and `/recent` already work this way.

## Key decisions
| Decision | Alternatives rejected | Reason | Cost |
|----------|-----------------------|--------|------|
| Use `repository.count()` | `findAll().size()`, or reuse `stats().total()` | `count()` runs one `COUNT(*)` and loads no entities. `stats()` loads all rows and computes unrelated fields. | None. It is a new one-line service method. |
| New `TaskCount` record DTO | Return a `Map<String, Long>`, or a bare `long` | Matches the DTO rule (controllers return DTOs) and the `TaskStats` style. A typed record gives a stable field name `total`. A bare `long` would not be a JSON object. | One new small file. |
| Literal `@GetMapping("/count")` in `TaskController`, no `@RequestParam` | A separate controller, or a query-parameter variant | Mirrors `/stats` and `/recent`. An undeclared parameter is ignored by Spring, which satisfies FR-5 without code. | None. |
| Compute on every request, no cache (A-2) | Cache or a counter field | A fresh count matches `GET /api/tasks` and keeps AC-3 true after create and delete. The table is small. | One `COUNT(*)` per call. |
| No `long` to `int` narrowing | Cast to `int` | `count()` returns `long`, and `TaskStats` already uses `long`. It avoids overflow handling. | None. |

## Error handling, security and testability
**Error handling.** The method has no input, so no validation or typed exception is needed. An unexpected database failure falls back to Spring's default 500 for any endpoint today. No stack trace or SQL is added by this change, and the existing `ApiError` shape is unchanged.

**Security** (checked against the security-scanning skill):
- Secrets: none introduced.
- Injection: no SQL is written and no user input is used. `count()` is a Spring Data method.
- XSS: the response is a number only (NFR-3), and the UI is untouched.
- Input validation: nothing is accepted. Ignored query parameters are never read.
- Exposure: one new read-only endpoint, as open as the other endpoints (no authentication by design, NFR-4). It reveals only the row count. No actuator or H2 console change.
- Dependencies: none added. Logging: nothing new is logged.

**Testability.** `TaskService` is constructor-injected, so it is testable with the existing test setup.
- API test (new `TaskCountApiTest`, using `@SpringBootTest(webEnvironment = RANDOM_PORT)` with the same annotation as `TaskApiTest` and `RecentTasksApiTest` so the cached context is reused). Tests must clean the table in `@BeforeEach` and `@AfterEach`, as `RecentTasksApiTest` does. Cases:
  1. Mixed completed and open tasks give the right `total`.
  2. An empty store gives `{"total": 0}`.
  3. `total` goes up by 1 after POST and down by 1 after DELETE.
  4. `/count` returns 200 with a `total` field, not a 400 or 404, and not a task body. A query string such as `?completed=true&limit=x` gives the same total.
  5. The `total` value is a JSON number (`isIntegralNumber()`).
- Service test (in `TaskServiceTest` or a small new class): `count()` returns the repository count.
- Regression: the existing suites (`TaskApiTest`, `RecentTasksApiTest`, service tests) run unchanged. Playwright API spec `tests/e2e/task-api.spec.js` may get one count check. This is optional and for the plan to decide.

## Coverage
| AC | Satisfied by | Path |
|----|--------------|------|
| AC-1 | `TaskController.count()` → `TaskService.count()` → `repository.count()`, `TaskCount` | 200 and `{"total": n}` over all rows, completed included |
| AC-2 | Same path | `count()` returns 0, giving `{"total": 0}` |
| AC-3 | Same path, computed per request (A-2) | POST adds a row and DELETE removes one, and the next call reads the new `COUNT(*)` |
| AC-4 | No change to existing mappings. Literal route wins over `/{id}` | Existing tests and a regression run. The new API test case 4 checks `/count` is not treated as an id. |
| AC-5 | New `TaskCountApiTest` and service test | The four required cases above (mixed, empty, create and delete, not `/{id}`) |
| AC-6 | `README.md` | New API table row and example response |

Every AC has a path. None is left without one.

## Risks
| Risk | Impact | Mitigation |
|------|--------|------------|
| Route precedence is assumed from Spring MVC behavior, not from a project test | `/count` could be handled as `/{id}` and return 400 | Test case 4 asserts it directly. The same pattern already works for `/stats` and `/recent`. |
| Test data leaks between the API test classes that share one H2 database and one cached context | Wrong `total` in the tests (AC-5) | Clear the table before and after each test. Assert on differences (before and after) where an absolute value is not fixed. |
| A-3: the response for non-GET methods on `/count` is not defined by the story | A reviewer may expect a specific status | The plan should not assert a specific status beyond "not a 2xx success". Otherwise leave as the framework default. |
| The count is not scoped to an owner (A-1) although the story says "my tasks" | Would be wrong if authentication is added later | Known limitation of the single-user demo. Note it in the README entry. |
