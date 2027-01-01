# Todo Manager: GitHub Copilot SDLC Capstone

Spring Boot (Java 17) task manager with an AI-driven, human-gated SDLC pipeline. A user story goes through requirements, architecture, design review, planning, implementation, code review, verification and a pull request, with an approval gate between phases. The pipeline runs from GitHub Copilot, entered through the `sdlc-orchestrator` agent; this repository is GitHub Copilot only: every agent, skill and hook lives under `.github/`.

This repository starts from the finished task-management enhancements: validation and structured errors, priority, due dates and overdue flag, filtering and search, statistics, a web UI and tests. It is the GitHub Copilot counterpart of `Capstone_Claude_SDLC`: the application is the same, and the pipeline moved from `.claude/` to `.github/`.

## Layout

| Path | Content |
|------|---------|
| `todo-app/` | Spring Boot application (REST API and static UI) |
| `db/` | Reference schema and sample data (H2) |
| `tests/` | Gherkin features and Playwright suite |
| `scripts/` | Build, run and E2E scripts (PowerShell) |
| `.github/` | GitHub Copilot setup: orchestrator and phase subagents (`agents/*.agent.md`), the two PowerShell gate guards and their registration files (`hooks/`), the five reusable skills (`skills/<name>/SKILL.md`), the artifact templates and PR template (`skills/sdlc/`), the one repository PRs go to (`publish.json`), and `copilot-instructions.md` |
| `.vscode/mcp.json` | The `atlassian` MCP server that stories are read from |
| `workflow-runs/` | One folder per orchestrator run (artifacts `01` to `08` and `state.json`), committed with the PR as evidence |
| `SDLC-PIPELINE.md` | Phases, gates, retries and PR publishing |

## Prerequisites

- JDK 17+
- Node.js 18+ (E2E tests only)
- GitHub Copilot with custom agents (subagents), agent skills and hooks: Copilot Chat in VS Code, or the Copilot CLI. For the orchestrator, the `atlassian` MCP server signed in (see [mcp.md](mcp.md)), because stories are read from Jira; `git`; `gh` (to raise PRs); Windows PowerShell (the hooks run with `powershell.exe`)

Maven is not required; the Maven wrapper is included.

## Build and test

```powershell
.\scripts\build.ps1        # compiles, runs 93 JUnit tests, builds todo-app/target/todo-app-0.0.1-SNAPSHOT.jar
.\scripts\test-e2e.ps1     # runs 14 Playwright tests, HTML report in tests/playwright-report
.\scripts\test-hooks.ps1   # runs 71 checks on the two hook guards with sample VS Code and Copilot CLI payloads
```

Or directly with Maven: `cd todo-app && ./mvnw --batch-mode verify` (PowerShell: `.\mvnw.cmd -B verify`).

## Run locally

```powershell
.\scripts\run.ps1
```

Open http://localhost:8080. Data is stored in `todo-app/data/` (H2 file database). Health: http://localhost:8080/actuator/health.

## API

| Method | Path | Notes |
|--------|------|-------|
| GET | `/api/tasks?completed=&priority=&q=` | Filters combine with AND; sorted by due date, nulls last |
| GET | `/api/tasks/stats` | total, completed, pending, overdue, byPriority |
| GET | `/api/tasks/recent?limit=` | Most recently updated tasks first (equal `updatedAt`: higher id first), completed tasks included; default 5, `limit` 1 to 50; 400 for any other `limit` |
| GET | `/api/tasks/count` | Total number of tasks, completed and open. No parameters (any are ignored). 200 `{"total": n}`. The app is single-user, so the count covers all tasks with no per-owner scoping |
| GET | `/api/tasks/{id}` | 404 with JSON error if missing |
| POST | `/api/tasks` | `title` required (max 100); `priority` LOW/MEDIUM/HIGH (default MEDIUM); optional `dueDate` |
| PUT | `/api/tasks/{id}` | Replaces the task |
| PATCH | `/api/tasks/{id}/complete?value=true` | Set completion |
| DELETE | `/api/tasks/{id}` | 204 |

Example response of `GET /api/tasks/recent?limit=3` (captured from the running app and formatted for reading; the task updated last comes first):

```json
[
  {
    "id": 2,
    "title": "Review pull requests (urgent)",
    "description": null,
    "completed": true,
    "priority": "HIGH",
    "dueDate": null,
    "overdue": false,
    "createdAt": "2026-12-19T11:03:06.798657Z",
    "updatedAt": "2026-12-19T11:03:09.133128Z"
  },
  {
    "id": 3,
    "title": "Plan the sprint",
    "description": "Pick stories for next week",
    "completed": false,
    "priority": "LOW",
    "dueDate": null,
    "overdue": false,
    "createdAt": "2026-12-19T11:03:07.934616Z",
    "updatedAt": "2026-12-19T11:03:07.934616Z"
  },
  {
    "id": 1,
    "title": "Write status report",
    "description": "Weekly report for the team",
    "completed": false,
    "priority": "HIGH",
    "dueDate": "2026-12-30",
    "overdue": false,
    "createdAt": "2026-12-19T11:03:05.530934Z",
    "updatedAt": "2026-12-19T11:03:05.530934Z"
  }
]
```

Example response of `GET /api/tasks/count` (captured from the running app with the three sample tasks of `db/seed.sql` loaded):

```json
{"total":3}
```

Errors: `{status, error, message, fieldErrors[]}`.

`GET /api/tasks/recent` was added by story US-108 (Jira KAN-4) in the Claude Code project and is already part of this application. Run the orchestrator on a different story.

## One-time setup for the pipeline

The pipeline needs a Git history with `main` pushed to GitHub, because every story branches from an up-to-date `main` and ends in a pull request. The repository PRs go to is pinned in [`.github/publish.json`](.github/publish.json) (`Divyam2585/Copilot_Capstone`); create that empty repository, or edit the file on purpose to point at yours before the first run.

1. Create an empty repository on GitHub with the name in `.github/publish.json`.
2. Commit and push this folder:

   ```bash
   git init -b main
   git add -A
   git commit -m "Initial commit: Todo Manager with GitHub Copilot SDLC pipeline"
   git remote add origin https://github.com/Divyam2585/Copilot_Capstone.git
   git push -u origin main
   ```

3. Let the pipeline open PRs: run `gh auth login`. If you are not signed in, the orchestrator stops before pushing and tells you so.
4. Connect Jira: start the `atlassian` MCP server and sign in (see [mcp.md](mcp.md)).

## Run the pipeline

```bash
git switch main && git pull
```

Stories are written in Jira (project KAN) and read from there; the pipeline does not read story files from the repository.

**VS Code.** Open this folder, open Copilot Chat in Agent mode, select the `sdlc-orchestrator` agent in the agent picker, and give it the Jira issue key:

```
KAN-5
```

Use the key of the story you want built. KAN-4 (US-108) is already in this application.

**Copilot CLI.** Start `copilot` in the repository root and run the same command.

Copilot pauses for your approval at each gate and raises the PR only after you accept the final gate. You can also pick the `sdlc-orchestrator` agent yourself and give it the issue key; it follows the same procedure. See [SDLC-PIPELINE.md](SDLC-PIPELINE.md) for the phases, retries, the PR script and the story format.

## Project guide

- [workflow-runs/](workflow-runs/): each story's requirements, design, plan, review and verification, one folder per run
- [SDLC-PIPELINE.md](SDLC-PIPELINE.md): the eight-phase cycle and approval gates
- [CHANGELOG.md](CHANGELOG.md): project changes
- [mcp.md](mcp.md): Jira MCP setup (stories are read from Jira)
- [.github/skills/sdlc/pr-template.md](.github/skills/sdlc/pr-template.md): PR description and reviewer checklist
- [.github/copilot-instructions.md](.github/copilot-instructions.md): project conventions Copilot follows
- [.github/publish.json](.github/publish.json): the repository and base branch PRs are published to; the publish guard refuses any other `origin`

## Known limitations

- No authentication; single-user demo.
- Schema managed by Hibernate `update`; use Flyway or Liquibase for production.
- Stats are computed in memory.
- The hooks are two PowerShell scripts run by `powershell.exe`, registered in `.github/hooks/sdlc-guards.json` (VS Code) and `.github/hooks/sdlc-guards.cli.json` (Copilot CLI), and in the frontmatter of four subagents. They are Windows-only; on macOS or Linux they would need `pwsh` or a port. Hooks are a preview feature of Copilot Chat, so check that yours are loaded (see "Gate enforcement" in [SDLC-PIPELINE.md](SDLC-PIPELINE.md)).
- Hook guards keep the pipeline in order (no phase before its gate is approved, no `git push` or `gh pr create` before the final gate). They are guardrails, not a security boundary; see "Gate enforcement" in [SDLC-PIPELINE.md](SDLC-PIPELINE.md).
- The restricted shells of the review, verification, implementation and PR agents depend on the host running agent-level hooks or reporting the calling agent's name; otherwise only each agent's tool list limits it.
- There is no CI workflow in this repository; the verification phase runs `mvnw verify` before a PR is prepared.
