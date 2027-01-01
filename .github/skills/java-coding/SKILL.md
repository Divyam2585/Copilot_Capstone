---
name: java-coding
description: "Conventions for changing the Spring Boot (Java 17) Todo app: layering, DTOs, Bean Validation, error handling, time, and dependencies. Used by sdlc-implementation; sdlc-code-review and sdlc-architecture use it as the checklist for what fits."
user-invocable: false
---

# Java coding

Code is under `todo-app/src/main/java/com/capstone/todo/`. Read the neighbouring class before you add one.

## Rules

1. **Layering:** `controller` -> `service` -> `repository`. Controllers only map HTTP to service calls; rules live in `TaskService`; only `TaskRepository` touches JPA. No entity (`model.Task`) goes out of the service; controllers take and return DTOs (`TaskRequest`, `TaskResponse`, `TaskStats`).
2. **Validation:** put Bean Validation annotations on `TaskRequest` and use `@Valid` in the controller. Do not hand-check what an annotation can check. A rule that needs a custom error gets its own exception class in `exception/`.
3. **Errors:** throw a typed exception (for example `TaskNotFoundException`, `InvalidLimitException`) and map it in `GlobalExceptionHandler` to `ApiError` `{status, error, message, fieldErrors[]}`. Never return a stack trace or an internal message to the client.
4. **Time:** inject the `Clock` from `ClockConfig`; never call `LocalDate.now()` or `Instant.now()` directly, so tests can fix the date.
5. **Queries:** use Spring Data derived or `@Query` methods with bound parameters. Never build SQL by string concatenation.
6. **Style:** Java 17 (records and `switch` expressions are fine where the code already uses them), constructor injection, no field `@Autowired`, no `public` fields, no wildcard imports, no unused code, no commented-out code.
7. **Smallest change:** do not refactor unrelated code or rename public API fields. Add no dependency to `pom.xml` unless the approved plan lists it.
8. **Secrets and data:** no credentials, tokens or personal data in code, tests or properties.

## Before you finish

Run `cd todo-app && ./mvnw --batch-mode test` (PowerShell: `.\mvnw.cmd -B test`) and report the exact counts. Then check the new code against rules 1 to 6 once more.
