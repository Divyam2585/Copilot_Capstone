---
name: sdlc
description: "Run the full eight-phase SDLC cycle for a Jira user story, from requirements to an opened pull request, with human approval gates. Use as /sdlc followed by the Jira issue key."
argument-hint: "<Jira issue key of the story, e.g. KAN-4>"
user-invocable: true
disable-model-invocation: true
---

The Jira story is whatever the user typed after `/sdlc`: an issue key such as `KAN-4`, or a Jira issue URL.

If nothing follows `/sdlc`, ask the user for the Jira issue key and stop. Stories are read from Jira only, never from a local file or pasted text.

The full orchestration procedure lives in one place: `.github/agents/sdlc-orchestrator.agent.md`. Read that file completely with your file-read tool, ignore its frontmatter, and from here on act as the Orchestrator it describes, following its body exactly with the story above. Do not restate, shorten, or skip any of it. If the file is missing or unreadable, stop and tell the user.

Run it in this main chat session. Do not launch `sdlc-orchestrator` as a subagent: subagents cannot launch the phase subagents or ask the user the approval questions, so the phases would never run. Alternatively, select the `sdlc-orchestrator` agent yourself (the agent picker in VS Code, `/agent` in the Copilot CLI) and give it the issue key; it follows the same procedure.
