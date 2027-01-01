# 01 Requirements: US-109

## Story
- **ID and title**: US-109, Count tasks with GET /api/tasks/count
- **Source**: Jira issue KAN-5, https://divyamkumari2585.atlassian.net/browse/KAN-5 (read by the orchestrator)
- **Story**: As a task owner, I want to get the number of my tasks in one call, so that I can show a task total without downloading the whole list.

## Goal
Add a read-only endpoint `GET /api/tasks/count`. It returns the total number of stored tasks, completed and open, as `{"total": n}`.

## Functional requirements
| ID | Requirement | Traces to |
|----|-------------|-----------|
| FR-1 | `GET /api/tasks/count` returns 200 with a JSON object `{"total": n}`. `n` is the number of all stored tasks, completed and not completed. | AC-1, decision 1 |
| FR-2 | With no tasks stored, the response is 200 with `{"total": 0}`. | AC-2, decision 3 |
| FR-3 | The total reflects the current data. It goes up by 1 after a task is created and down by 1 after a task is deleted. | AC-3 |
| FR-4 | `/count` is matched as its own route and is never handled as `/{id}`. It does not return a 400 type error or a 404 for a non-numeric id. | AC-4, AC-5, decision 4 |
| FR-5 | The endpoint takes no query parameters. Any query parameter, for example `?completed=true` or `?limit=x`, is ignored and does not change the total or cause an error. | Decision 2 |
| FR-6 | Existing `/api/tasks` endpoints keep their current behavior. This includes `GET /api/tasks`, `/stats`, `/recent`, `/{id}`, POST, PUT, PATCH and DELETE. | AC-4, decision 4 |

## Non-functional requirements
| ID | Requirement |
|----|-------------|
| NFR-1 | The response is a JSON object with a single numeric field `total`. The field name is case-sensitive. |
| NFR-2 | No database schema change and no new dependency. The layering `TaskController` → `TaskService` → `TaskRepository` is kept. |
| NFR-3 | The endpoint returns only a count. It returns no task data, so no user text needs escaping. |
| NFR-4 | The app has no authentication (single-user demo). The endpoint adds no access control, so it is as open as the existing endpoints. |

## Acceptance criteria
Restarted at AC-1 for this run. Story IDs in brackets.

| ID | Criterion | Story ID |
|----|-----------|----------|
| AC-1 | `GET /api/tasks/count` returns 200 and `{"total": n}`, where `n` is the number of all stored tasks, completed ones included. | AC-01 |
| AC-2 | With no tasks, `GET /api/tasks/count` returns `{"total": 0}`. | AC-02 |
| AC-3 | After a task is created, the total increases by 1. After a task is deleted, it decreases by 1. | AC-03 |
| AC-4 | The existing `/api/tasks` endpoints, including `/stats`, `/recent` and `/{id}`, behave as before. | AC-04 |
| AC-5 | Automated tests cover: the total with mixed completed and open tasks, the empty case, the change after create and delete, and that `/count` is not handled as `/{id}`. | AC-05 |
| AC-6 | `README.md` documents `GET /api/tasks/count` in the API table, with an example response. | AC-06 |

All six can be observed and pass or fail. AC-1 to AC-3 are checked on the API response. AC-4 is checked with the existing tests plus a regression run. AC-5 and AC-6 are checked by reviewing the test files and README.

## Constraints, assumptions and out of scope

**Facts and decisions from the story (already confirmed)**
- Response is 200 with `{"total": n}` and counts all tasks.
- No query parameters. Any parameter is ignored.
- The empty case returns `{"total": 0}`.
- `/count` is not handled as `/{id}`. Existing endpoints are unchanged.
- The story names `GET /api/tasks/recent` (US-108) as the reference pattern. It is in `TaskController` with mappings `""`, `/stats`, `/recent` and `/{id}`.

**Assumptions I propose (not yet approved)**
- A-1: "Tasks" means every row in the task table. There is no per-owner scoping, because the app has no authentication.
- A-2: The count is computed at request time, not cached, so it matches what `GET /api/tasks` would list.
- A-3: Only GET is supported on `/count`. Other methods (POST, PUT, DELETE) return whatever the framework returns today for an unsupported method. The story does not define a specific response.
- A-4: The response field `total` is a JSON number (integer), not a string.

**Out of scope (from the story)**
- Filters on `/count`.
- Counts per priority or status.
- Database changes.
- Any UI change.

## Open questions
None. The story lists its decisions as confirmed and I found no ambiguity that changes scope, security, storage or how success is measured.
