# Jira MCP setup

The pipeline reads every story from Jira (project KAN) through the `atlassian` MCP server. There is no file-based fallback: if the server is not signed in, the orchestrator stops and asks you to connect it.

Before connecting a work Jira site, confirm your organization allows the Atlassian MCP endpoint.

## Configuration

The server is declared in [`.vscode/mcp.json`](.vscode/mcp.json), which VS Code reads from the workspace:

```json
{
  "servers": {
    "atlassian": {
      "type": "http",
      "url": "https://mcp.atlassian.com/v2/mcp"
    }
  }
}
```

It holds no credential. Sign-in is OAuth in your browser, so there is no token to store. Keep the server name `atlassian`: the orchestrator's tool list (`atlassian/getJiraIssue` and the others in `.github/agents/sdlc-orchestrator.agent.md`) refers to it by that name.

## Connect

**VS Code (GitHub Copilot Chat)**

1. Open this folder in VS Code. Open `.vscode/mcp.json` and choose **Start** above the `atlassian` entry, or run **MCP: List Servers** from the Command Palette, pick `atlassian` and start it. Trust the server when asked.
2. Sign in to Atlassian in the browser window that opens. The server should then show as running, and its tools appear in the chat tools picker.
3. Check it with a read-only request for a story you can see, for example by giving the `sdlc-orchestrator` agent `KAN-4`, which reads the issue and shows its summary before doing anything else.

**Copilot CLI**

The CLI does not read `.vscode/mcp.json`. Add the same server to its own MCP configuration: run `/mcp add` (type HTTP, name `atlassian`, URL `https://mcp.atlassian.com/v2/mcp`) or add it to `~/.copilot/mcp-config.json`, then sign in when it asks. Check it the same way, by giving the `sdlc-orchestrator` agent `KAN-4`.

## What the pipeline does with Jira

- It reads one issue per run (`getJiraIssue`). When it picks the story up it moves the issue to In Progress. After the PR is raised it adds one comment (phases done, artifacts, review and verification results, PR link) and moves the issue to Done. It never creates or edits issues. If a status move or comment fails, it tells you and carries on.
- Subagents cannot reach Jira; the orchestrator passes them the story text it read.
- The story format is in "Provide the story from Jira" in [SDLC-PIPELINE.md](SDLC-PIPELINE.md).

Never paste credentials into chat or commit them to the repository. If a token was exposed, revoke it and create a replacement.
