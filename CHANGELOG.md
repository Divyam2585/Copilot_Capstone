# Changelog

## Add GET /api/tasks/count for the total number of tasks (US-109, Jira KAN-5)

- Add `GET /api/tasks/count`, which returns `{"total": n}` with the number of all tasks, completed and open. It takes no parameters; any query parameter is ignored. The route sits next to `/stats` and `/recent` and takes precedence over `/{id}`.
- Add the `TaskCount` record, `TaskService.count()` (read-only, uses `repository.count()`) and the `GET /count` route in `TaskController`. The change only adds code: existing endpoints, the UI, the schema and the dependencies are unchanged. Other methods on `/api/tasks/count` return a framework default error (405 for POST and PATCH, 400 for PUT and DELETE).
- Add 3 cases to `TaskServiceTest`, the new `TaskCountApiTest` (11 tests) and one Playwright check; the JUnit total goes from 79 to 93 and the Playwright total from 13 to 14.
- Document the endpoint in `README.md`, with an example response and the new test counts.

## Port the SDLC pipeline to GitHub Copilot

- Make the `sdlc-orchestrator` agent the entry point of the pipeline and remove the `/sdlc` skill (`.github/skills/sdlc/SKILL.md`), which only forwarded to it. Select the agent and give it a Jira issue key; the docs, hook denial messages and `copilot-instructions.md` now say so. The artifact and PR templates stay in `.github/skills/sdlc/`.
- Require the PR title to start with `[AI-Generated] ` (on top of the `ai-generated` label and the PR footer), and have the orchestrator show the execution plan (run id, phases, gates) before phase 1.
- Set a `model:` (with a fallback) in every agent: orchestrator on a powerful reasoning model, requirements, architecture, design review and planning on reasoning-focused models, implementation on a coding-focused model, code review, verification and task-reviewer on balanced models, and PR on a fast model.
- Add five reusable skills in `.github/skills/<name>/SKILL.md`: `story-analysis`, `test-case-generation` (covers API and UI tests), `java-coding`, `code-quality` and `security-scanning`. Each phase subagent reads the ones it needs through a `Skills:` line (requirements: story-analysis; architecture and design review: java-coding, security-scanning; planning: test-case-generation, story-analysis; implementation: java-coding, test-case-generation, code-quality; code review: none; verification: test-case-generation, security-scanning). They are not user-invocable.
- Start the project from `Capstone_Claude_SDLC` with the same Todo Manager application, tests, scripts and database files, and move the whole pipeline from `.claude/` to `.github/`: the orchestrator and the eight phase subagents plus `task-reviewer` as `.github/agents/*.agent.md`, the `/sdlc` skill with its artifact templates and PR template in `.github/skills/sdlc/`, the two PowerShell guards in `.github/hooks/`, and the publish target in `.github/publish.json`.
- Replace `CLAUDE.md` with `.github/copilot-instructions.md`, and `.mcp.json` with `.vscode/mcp.json` (the `atlassian` server only; the pipeline never used the GitHub MCP server).
- Register the guards for GitHub Copilot in two files: `.github/hooks/sdlc-guards.json` for VS Code Copilot Chat and `.github/hooks/sdlc-guards.cli.json` for the Copilot CLI. The guards read both payload shapes, find the project root from their own location instead of `CLAUDE_PROJECT_DIR`, and know the Copilot tool names (`run_in_terminal`, `create_file`, `replace_string_in_file`, `runSubagent`, `bash`, `powershell`, `create`, `edit`, `apply_patch`, `task`).
- The workflow guard now also blocks reading or writing `.env*` files, which replaces the `Read(.env)` deny rule that Claude Code had in `settings.json`.
- The shell guard takes the role of the four restricted subagents from `-Role` in their own hook, or from the name of the calling agent when the host reports it.
- Make the eight phase agents subagent-only (`user-invocable: false`) so the agent picker cannot start a phase and bypass the gates; the orchestrator lists them in `agents:` and cannot itself be launched as a subagent.
- Change the commit trailer to `Co-authored-by: GitHub Copilot <noreply@github.com>`, and the PR footer and Jira comment sign-off to GitHub Copilot.
- Leave `workflow-runs/` empty: the US-108 run belongs to the Claude project. The US-108 feature itself (`GET /api/tasks/recent`) is part of the copied application, so a new run needs a different story.
- Rewrite `README.md`, `SDLC-PIPELINE.md` and `mcp.md` for Copilot.

## Add GET /api/tasks/recent for recently updated tasks (US-108, Jira KAN-4)

- Add `GET /api/tasks/recent`, which returns the most recently updated tasks first (equal `updatedAt`: higher id first, tasks without `updatedAt` last, completed tasks included). The optional `limit` is 1 to 50 and defaults to 5. Any other `limit` that reaches the app returns 400 in the existing error shape with the message `limit must be a whole number from 1 to 50.`. A malformed percent-escape such as `limit=%ZZ` is rejected by Tomcat with 400 in Spring Boot's default error body instead.
- Add `InvalidLimitException` with a handler in `GlobalExceptionHandler`, `TaskRepository.findAllBy(Pageable)`, `TaskService.recent` with a strict ASCII-digit parse, and the `GET /recent` route in `TaskController`. The change only adds code: existing endpoints, the UI, the schema and the dependencies are unchanged.
- Add `RecentTasksServiceTest` (30 tests) and `RecentTasksApiTest` (36 tests); the JUnit total goes from 13 to 79.
- Document the endpoint in `README.md`, with an example response and the new test count.

## Task management enhancements

- Validate task input and return structured errors; add priority, due date with an overdue flag, filtering and search, statistics, created and updated timestamps, and a web UI.
- Add JUnit tests, Gherkin features and a Playwright suite.
