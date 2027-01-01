# 03 Design review: US-109

## Coverage
| Requirement / AC | Design element | Status |
|---|---|---|
| FR-1, AC-1 | `GET /count` → `TaskService.count()` → `repository.count()` → `TaskCount(long total)` | Covered |
| FR-2, AC-2 | Same path. `COUNT(*)` on an empty table returns 0. | Covered |
| FR-3, AC-3, A-2 | Computed per request. It runs inside a read-only transaction, so it sees committed creates and deletes. | Covered |
| FR-4, AC-4 | Literal `/count` is more specific than `/{id}`. Existing mappings are untouched. | Covered. Test case 4 proves it. |
| FR-5 | No `@RequestParam` is declared, so query parameters are ignored. | Covered |
| FR-6, AC-4 | No change to existing mappings. | Covered |
| NFR-1, A-4 | A record with a `long` field is written by Jackson as a JSON integer. | Covered |
| NFR-2, NFR-3, NFR-4 | No schema or dependency change. Only a number is returned. No authentication, as before. | Covered |
| AC-5 | `TaskCountApiTest` (5 cases) plus a service test | Covered |
| AC-6 | README API table row and example | Covered. It does not say where the example is placed (F-4). |

Gaps: none that leave an AC without a path. F-1 to F-4 below are accuracy and test-design points.

## Checks run
I read both artifacts and the code they refer to. The code was `TaskController`, `TaskService`, `TaskRepository`, `TaskStats`, `GlobalExceptionHandler`, `RecentTasksApiTest`, and the test class annotations. I also read the README API table and known limitations, and followed the security-scanning and java-coding skills by reading and comparing. I ran no commands, scanners or tests.

## Findings
| ID | Severity | Blocking? | Issue | Evidence | Suggested fix |
|----|----------|-----------|-------|----------|---------------|
| F-1 | Low | Advisory | The architecture says other methods on `/count` return 405 today. That is only true for POST and PATCH. `PUT` and `DELETE` on `/api/tasks/count` match `PUT /{id}` and `DELETE /{id}` with `id="count"`. They fail with `MethodArgumentTypeMismatchException`, which `GlobalExceptionHandler.typeMismatch` maps to 400 ("Invalid value for parameter 'id'"). | `TaskController` has `@PutMapping("/{id}")` and `@DeleteMapping("/{id}")` but no `/count` mapping for those methods. `GlobalExceptionHandler` maps `MethodArgumentTypeMismatchException` to 400. | Change the contract row "Other methods on `/count`" to: POST and PATCH give 405, PUT and DELETE give 400 (framework default, A-3). Keep the risk-table rule that tests assert only "not 2xx", or assert nothing on this. This needs no code change. |
| F-2 | Low | Advisory | Test case 4 (FR-5) reads "same total with `?completed=true&limit=x`". It proves the parameters are ignored, but it does not guard against a later change that adds `@RequestParam` to `count()`. | `recent` declares `@RequestParam String limit`, so a copy of that pattern is a plausible slip. | Have test case 4 assert `total` equals the unfiltered total with at least one completed and one open task. Then `?completed=true` ignored versus applied gives different numbers. |
| F-3 | Low | Advisory | The test plan uses an absolute `total` while also saying to "assert on differences where an absolute value is not fixed". The API test classes share one H2 file and one cached context, so the ordering between classes matters. `RecentTasksApiTest` clears the table before and after each test with `repository.deleteAll()`. The plan does not say that `TaskCountApiTest` must use the same clearing, although the architecture text says it should. | `RecentTasksApiTest` has `@BeforeEach clearBefore` and `@AfterEach clearAfter`. | In the plan, require `repository.deleteAll()` in both hooks, as `RecentTasksApiTest` does. Then absolute assertions are safe. Include the create/delete step (AC-3) in a single test so its result does not depend on other tests. |
| F-4 | Low | Advisory | AC-6 requires a README example. The README example for `/recent` is "captured from the running app". The design does not say to capture the `count` example the same way. | README line 59 ("captured from the running app"). | In the plan, capture the example from the running app (`{"total": n}` with a real value). Add the single-user note from the A-1 risk next to the README row: the count covers all tasks, with no per-owner scoping. |
| F-5 | Low | Advisory | The service test could be a mock-free `@SpringBootTest` test, as `TaskServiceTest` and `RecentTasksServiceTest` are. The design says "a small service test" but does not give the setup. A test that mocks the repository would not match the existing style and would only test a one-line delegation. | Both existing service tests use `@SpringBootTest` with `@Autowired`. | Add `count()` cases to `TaskServiceTest` using the real repository: empty gives 0, and after creating tasks of both states the count matches. Do not add a mock-based class. |

Security (checked with the security-scanning skill by reading the design and code; no scanner ran):
- **Secrets:** none introduced.
- **Injection:** no SQL is written, and `count()` is an inherited Spring Data method.
- **XSS:** numeric output only, and no UI change.
- **Input validation:** the endpoint accepts no input. Unread query parameters are harmless.
- **Error leakage:** there is no new error path. An unexpected database failure gets the default 500, as for other endpoints. The F-1 400 uses the existing handler and shows only the parameter name.
- **Exposure:** one new read-only endpoint, as open as the others (NFR-4, README "No authentication; single-user demo"). It reveals only a row count.
- **Dependencies and logging:** nothing added, nothing logged.

No security finding.

Other design points checked, with no finding:
- `TaskService` is `@Transactional` at class level. Adding `@Transactional(readOnly = true)` on `count()` matches `stats()` and `recent()`.
- `TaskStats` already uses `long`, so `TaskCount(long)` is consistent and needs no narrowing.
- Calling `repository.count()` needs no new repository method. `JpaRepository` provides it, and the existing `JpaSpecificationExecutor` does not clash with it.
- The literal route precedence is standard Spring MVC behaviour, and `/stats` and `/recent` already rely on it.
- Scale: one `COUNT(*)` per call is cheap on this table. Nothing is cached, so nothing can go stale.

## Open questions
None. The story's decisions are confirmed and A-1 to A-4 were approved.

## Trade-offs (no action needed)
- Computing per request, with no cache, costs one `COUNT(*)` per call. It keeps AC-3 true with no invalidation logic.
- A dedicated `TaskCount` record is one more small file than returning a `Map`. It gives a typed, stable field name and matches `TaskStats`.
- Leaving unsupported methods at the framework default (A-3) is cheap. The cost is the mixed 405 and 400 results from F-1, which is a known limitation of the existing `/{id}` design.

## Decisions needed
| # | Decision | Recommended default |
|---|----------|---------------------|
| D-1 | Correct the contract note for non-GET methods (F-1), or leave the architecture text as it is? | Correct it to "POST and PATCH 405, PUT and DELETE 400". Tests assert only "not 2xx". No code change. |
| D-2 | Add one optional count check to the Playwright API spec `tests/e2e/task-api.spec.js` (left open in the architecture)? | Add it, and leave the decision to the plan. It is a small check and does not affect the verdict. Skip it if the plan wants the smallest change. |
| D-3 | Accept F-2 to F-5 as plan requirements? | Yes. They refine the tests and README and change no behaviour. |

## Verdict
**Approve with changes.** The design satisfies every AC and adds no security, dependency or schema risk. Before the plan, correct the F-1 contract note and carry F-2 to F-5 into the plan. None of them blocks the build.
