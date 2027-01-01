# PreToolUse hook for GitHub Copilot (VS Code Chat and Copilot CLI). Windows PowerShell 5.1 compatible.
#  1. Subagent launch: enforce SDLC phase order, artifact presence, and approval gates.
#  2. File writes: block secret-like content in workflow artifacts, CHANGELOG.md and the PR body.
#  3. File reads and writes: block .env* files (the Copilot replacement for a Read deny rule).
# Fails closed: any unexpected error denies the call. Keep this file ASCII (PowerShell 5.1 reads it as ANSI).
#
# The hook is registered for every tool call and decides by tool name, so it does not depend on matcher support.
# Two payload shapes are understood:
#   VS Code Chat : { tool_name, tool_input (object), cwd, agent_type, ... }
#   Copilot CLI  : { toolName, toolArgs (JSON string), cwd, ... }

$stages = @(
    @{ Agent = 'sdlc-requirements';   File = '01-requirements.md';   Gate = 'requirements'  },
    @{ Agent = 'sdlc-architecture';   File = '02-architecture.md';   Gate = 'architecture'  },
    @{ Agent = 'sdlc-design-review';  File = '03-design-review.md';  Gate = 'design-review' },
    @{ Agent = 'sdlc-planning';       File = '04-plan.md';           Gate = 'plan'          },
    @{ Agent = 'sdlc-implementation'; File = '05-implementation.md'; Gate = $null           },
    @{ Agent = 'sdlc-code-review';    File = '06-code-review.md';    Gate = 'review'        },
    @{ Agent = 'sdlc-verification';   File = '07-verification.md';   Gate = 'final'         },
    @{ Agent = 'sdlc-pr';             File = '08-pr.md';             Gate = $null           }
)

$secretPatterns = @(
    'AKIA[0-9A-Z]{16}',
    '-----BEGIN [A-Z ]*PRIVATE KEY-----',
    'gh[pousr]_[A-Za-z0-9]{36,}',
    '(?<![A-Za-z0-9])sk-[A-Za-z0-9_-]{20,}',
    'xox[abprs]-[A-Za-z0-9-]{10,}',
    'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}',
    '(?i)bearer\s+[A-Za-z0-9._~+/=-]{20,}',
    '(?i)[a-z][a-z0-9+.-]*://[^/\s:@]+:[^/\s:@]+@',
    '(?i)(password|passwd|pwd|secret|api[_-]?key|access[_-]?token|auth[_-]?token|client[_-]?secret)\s*[:=]\s*["'']?(?!<|\[|\*|\$|redacted)(?=[^\s"'']*[\d!@#%^&*+=/])[^\s"'']{8,}'
)

# Tool names, compared after lower-casing and dropping every character that is not a letter or digit.
$subagentTools = @('agent', 'task', 'runsubagent', 'subagent', 'invokeagent', 'customagent')
$writeTools    = @('write', 'edit', 'multiedit', 'create', 'createfile', 'replacestringinfile', 'multireplacestringinfile',
                   'inserteditintofile', 'applypatch', 'strreplaceeditor', 'strreplace', 'writefile', 'editfile', 'editfiles',
                   'replacestring', 'insertedit')
$readTools     = @('read', 'readfile', 'view', 'openfile')

function Deny([string]$reason) {
    # Both output shapes: top-level (Copilot CLI) and hookSpecificOutput (VS Code Chat and Claude-style hosts).
    $out = @{
        permissionDecision       = 'deny'
        permissionDecisionReason = $reason
        hookSpecificOutput       = @{
            hookEventName            = 'PreToolUse'
            permissionDecision       = 'deny'
            permissionDecisionReason = $reason
        }
    }
    Write-Output ($out | ConvertTo-Json -Depth 5 -Compress)
    exit 0
}

function Get-Field($obj, [string[]]$names) {
    if ($null -eq $obj) { return $null }
    foreach ($n in $names) {
        $p = $obj.PSObject.Properties[$n]
        if ($p -and $null -ne $p.Value -and "$($p.Value)" -ne '') { return $p.Value }
    }
    return $null
}

# Every string value inside a parsed JSON value (objects and arrays are walked).
function Get-AllStrings($o) {
    if ($null -eq $o) { return }
    if ($o -is [string]) { $o; return }
    if ($o -is [System.Management.Automation.PSCustomObject]) {
        foreach ($p in $o.PSObject.Properties) { Get-AllStrings $p.Value }
        return
    }
    if ($o -is [System.Collections.IEnumerable]) { foreach ($x in $o) { Get-AllStrings $x } }
}

# String values stored under a property that names a file (filePath, file_path, path, file, uri, fileName).
function Get-PathStrings($o) {
    if ($null -eq $o -or $o -is [string]) { return }
    if ($o -is [System.Management.Automation.PSCustomObject]) {
        foreach ($p in $o.PSObject.Properties) {
            if ($p.Value -is [string] -and $p.Name -match '(?i)^(file_?path|path|file|uri|file_?name)$') { $p.Value }
            else { Get-PathStrings $p.Value }
        }
        return
    }
    if ($o -is [System.Collections.IEnumerable]) { foreach ($x in $o) { Get-PathStrings $x } }
}

function Convert-ToPath([string]$p) {
    $s = $p.Trim()
    if ($s -match '^file:///?') {
        $s = $s -replace '^file:///?', ''
        try { $s = [System.Uri]::UnescapeDataString($s) } catch { }
    }
    return ($s -replace '\\', '/')
}

try {
    $raw = [Console]::In.ReadToEnd()
    if (-not $raw -or -not $raw.Trim()) { exit 0 }
    $in = $raw | ConvertFrom-Json

    $toolName = [string](Get-Field $in @('tool_name', 'toolName'))
    if (-not $toolName) { exit 0 }
    $key = ($toolName.ToLowerInvariant() -replace '[^a-z0-9]', '') -replace '^copilot', ''

    $ti = Get-Field $in @('tool_input', 'toolArgs', 'tool_args', 'toolInput')
    if ($ti -is [string]) {
        try { $ti = $ti | ConvertFrom-Json } catch { $ti = [pscustomobject]@{ input = [string]$ti } }
    }

    # The project root is two levels above this script (.github/hooks), whatever the working directory is.
    $root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path

    # ---- Subagent launch: phase order and approval gates -------------------------
    if ($subagentTools -contains $key) {
        $name = [string](Get-Field $ti @('agentName', 'agent_name', 'subagent_type', 'subagentType', 'agent_type', 'agentType', 'customAgent', 'custom_agent', 'agent', 'name'))
        if ($name -eq 'sdlc-orchestrator') {
            Deny "The orchestrator must run in the main session (select the sdlc-orchestrator agent), not as a subagent: subagents cannot launch the phase subagents or ask the approval questions."
        }
        $idx = -1
        for ($i = 0; $i -lt $stages.Count; $i++) {
            if ($stages[$i].Agent -eq $name) { $idx = $i }
        }
        if ($idx -lt 0) { exit 0 }   # not an SDLC phase agent

        $activePath = Join-Path $root 'workflow-runs\.active'
        if (-not (Test-Path -LiteralPath $activePath)) {
            Deny "No active SDLC run, so '$name' cannot start. Select the sdlc-orchestrator agent and give it a Jira issue key."
        }
        $runId = (Get-Content -LiteralPath $activePath -Raw).Trim()
        if ($runId -notmatch '^[A-Za-z0-9_-]+$') { Deny "Invalid run id in workflow-runs/.active." }

        $runDir = Join-Path $root "workflow-runs\$runId"
        $statePath = Join-Path $runDir 'state.json'
        if (-not (Test-Path -LiteralPath $statePath)) { Deny "Missing $statePath." }
        $state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json

        for ($k = 0; $k -lt $idx; $k++) {
            $f = Join-Path $runDir $stages[$k].File
            if (-not (Test-Path -LiteralPath $f) -or (Get-Item -LiteralPath $f).Length -eq 0) {
                Deny "Stage order violation: cannot run '$name' before '$($stages[$k].Agent)' has saved $($stages[$k].File)."
            }
            $gate = $stages[$k].Gate
            if ($gate -and ($state.approvals.$gate -ne $true)) {
                Deny "Approval required: gate '$gate' has not been approved by the user, so '$name' cannot start."
            }
        }
        exit 0
    }

    # ---- File reads and writes ------------------------------------------------------
    $isWrite = $writeTools -contains $key
    $isRead  = $readTools -contains $key
    if ($isWrite -or $isRead) {
        $strings = @(Get-AllStrings $ti)
        $paths = @(Get-PathStrings $ti | ForEach-Object { Convert-ToPath $_ })
        # apply_patch names its files in the patch text: "*** Add File: path", "*** Update File: path".
        foreach ($s in $strings) {
            foreach ($m in [regex]::Matches($s, '(?m)^\*\*\* (?:Add|Update|Delete) File: (.+?)\s*$')) {
                $paths += (Convert-ToPath $m.Groups[1].Value)
            }
        }

        foreach ($p in $paths) {
            if ($p -match '(^|/)\.env(\.[^/]*)?$') {
                Deny "Blocked: .env* files may contain secrets and must not be read or written ('$p')."
            }
        }

        if ($isWrite) {
            $relevant = @($paths | Where-Object {
                $_ -match '(^|/)workflow-runs/' -or $_ -match '(^|/)CHANGELOG\.md$' -or $_ -match '(^|/)target/pr-body\.md$'
            })
            if ($relevant.Count -gt 0) {
                $text = ($strings -join "`n")
                foreach ($pat in $secretPatterns) {
                    if ($text -cmatch $pat) {   # -cmatch: case-sensitive unless the pattern sets (?i)
                        Deny "Blocked: content written to '$($relevant[0])' looks like a secret or credential (pattern: $pat). Replace it with <redacted> and retry."
                    }
                }
            }
        }
    }
    exit 0
}
catch {
    Deny "workflow-guard error (failing closed): $($_.Exception.Message)"
}
