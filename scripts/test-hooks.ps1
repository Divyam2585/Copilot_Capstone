param([string]$Source = (Split-Path -Parent $PSScriptRoot))
# Tests the two hook guards in .github/hooks against sample VS Code Chat and Copilot CLI payloads.
# Builds a throwaway project under %TEMP%, so it changes nothing in this repository. It checks the scripts,
# not whether your Copilot host loaded them (see "Gate enforcement" in SDLC-PIPELINE.md).
$ErrorActionPreference = 'Stop'
$base = Join-Path $env:TEMP 'copilot-guard-test'
$proj = Join-Path $base 'proj'
if (Test-Path -LiteralPath $proj) { Remove-Item -LiteralPath $proj -Recurse -Force }
New-Item -ItemType Directory -Force "$proj\.github\hooks", "$proj\workflow-runs" | Out-Null
Copy-Item "$Source\.github\hooks\*.ps1" "$proj\.github\hooks\"
Copy-Item "$Source\.github\publish.json" "$proj\.github\"
Push-Location $proj
git init -q
git remote add origin https://github.com/Divyam2585/Copilot_Capstone.git
Pop-Location

$wf = "$proj\.github\hooks\workflow-guard.ps1"
$bg = "$proj\.github\hooks\bash-guard.ps1"
$script:pass = 0; $script:fail = 0

function Run-Guard([string]$script, $payload, [string]$role = '') {
    $json = $payload | ConvertTo-Json -Depth 8 -Compress
    if ($role) { $out = $json | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -Role $role }
    else       { $out = $json | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script }
    return (($out | Out-String).Trim())
}
function Expect([string]$name, [bool]$deny, [string]$out, [string]$contains = '') {
    $denied = $out -match '"permissionDecision":"deny"'
    $ok = ($denied -eq $deny)
    if ($ok -and $contains -and $deny -and ($out -notmatch [regex]::Escape($contains))) { $ok = $false }
    if ($ok) { $script:pass++; Write-Host "PASS  $name" }
    else { $script:fail++; Write-Host "FAIL  $name  (wanted deny=$deny) -> $out" }
}
# Payload shapes
function New-VsPayload($tool, $toolInput, $agent = $null) {
    $p = @{ hook_event_name = 'PreToolUse'; timestamp = '2026-12-22T10:00:00Z'; cwd = $proj; tool_name = $tool; tool_input = $toolInput }
    if ($agent) { $p.agent_type = $agent }
    return $p
}
function New-CliPayload($tool, $argsObj) {
    return @{ timestamp = 1797900000000; cwd = $proj; toolName = $tool; toolArgs = ($argsObj | ConvertTo-Json -Depth 8 -Compress) }
}
function Set-Run([hashtable]$approvals, [bool]$publish = $false, [string]$story = 'US-1') {
    $runId = '20260101-000000-us-1'
    $dir = "$proj\workflow-runs\$runId"
    New-Item -ItemType Directory -Force $dir | Out-Null
    Set-Content -LiteralPath "$proj\workflow-runs\.active" -Value $runId -NoNewline
    $state = @{ run_id = $runId; story_id = $story; approvals = $approvals; publish_authorized = $publish; decisions = @{} }
    Set-Content -LiteralPath "$dir\state.json" -Value ($state | ConvertTo-Json -Depth 5)
    return $dir
}
$noGates = @{ requirements = $false; architecture = $false; 'design-review' = $false; plan = $false; review = $false; final = $false }

$tok = 'ghp_' + ('A' * 36)
$aws = 'AKIA' + ('B' * 16)

Write-Host "== Phase order and gates =="
Expect 'no run: phase 2 denied (VS Code runSubagent)' $true (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; description = 'x'; agentName = 'sdlc-architecture' })) 'No active SDLC run'
Expect 'no run: phase 2 denied (CLI task)'            $true (Run-Guard $wf (New-CliPayload 'task' @{ agent_type = 'sdlc-architecture'; prompt = 'x'; description = 'x' })) 'No active SDLC run'
Expect 'no run: unrelated agent allowed'              $false (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; agentName = 'task-reviewer' }))
Expect 'orchestrator as subagent denied'              $true (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; agentName = 'sdlc-orchestrator' })) 'main session'
$dir = Set-Run $noGates
Expect 'run, no artifacts: phase 1 allowed'           $false (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; agentName = 'sdlc-requirements' }))
Expect 'run, no artifact: phase 2 denied'             $true (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; agentName = 'sdlc-architecture' })) 'Stage order violation'
Set-Content -LiteralPath "$dir\01-requirements.md" -Value '# 01 Requirements: US-1'
Expect 'artifact saved, gate open: phase 2 denied'    $true (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; agentName = 'sdlc-architecture' })) 'has not been approved'
$g = $noGates.Clone(); $g.requirements = $true; $null = Set-Run $g
Expect 'gate approved: phase 2 allowed (VS Code)'     $false (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; agentName = 'sdlc-architecture' }))
Expect 'gate approved: phase 2 allowed (CLI)'         $false (Run-Guard $wf (New-CliPayload 'task' @{ agent_type = 'sdlc-architecture'; prompt = 'x' }))
Expect 'gate approved: phase 4 still denied'          $true (Run-Guard $wf (New-VsPayload 'runSubagent' @{ prompt = 'x'; agentName = 'sdlc-planning' })) 'Stage order violation'
Expect 'Claude-style Agent/subagent_type also works'  $true (Run-Guard $wf (New-VsPayload 'Agent' @{ prompt = 'x'; subagent_type = 'sdlc-planning' })) 'Stage order violation'

Write-Host "== Secrets in artifacts =="
Expect 'create_file token in workflow-runs denied'    $true (Run-Guard $wf (New-VsPayload 'create_file' @{ filePath = "$proj\workflow-runs\r\01-requirements.md"; content = "token $tok" })) 'secret'
Expect 'create_file clean in workflow-runs allowed'   $false (Run-Guard $wf (New-VsPayload 'create_file' @{ filePath = "$proj\workflow-runs\r\01-requirements.md"; content = '# 01 Requirements' }))
Expect 'relative path + aws key denied'               $true (Run-Guard $wf (New-VsPayload 'replace_string_in_file' @{ filePath = 'workflow-runs/r/02.md'; oldString = 'a'; newString = $aws })) 'secret'
Expect 'CLI create token in CHANGELOG denied'         $true (Run-Guard $wf (New-CliPayload 'create' @{ path = "$proj\CHANGELOG.md"; file_text = $tok })) 'secret'
Expect 'CLI edit token in target/pr-body.md denied'   $true (Run-Guard $wf (New-CliPayload 'edit' @{ path = 'target/pr-body.md'; old_str = 'a'; new_str = $tok })) 'secret'
Expect 'token in an ordinary source file allowed'     $false (Run-Guard $wf (New-VsPayload 'create_file' @{ filePath = "$proj\todo-app\X.java"; content = $tok }))
Expect 'password assignment in artifact denied'       $true (Run-Guard $wf (New-VsPayload 'create_file' @{ filePath = 'workflow-runs/r/x.md'; content = ('pass' + 'word = Xy7!abcdef9') })) 'secret'
Expect '<redacted> value allowed'                     $false (Run-Guard $wf (New-VsPayload 'create_file' @{ filePath = 'workflow-runs/r/x.md'; content = ('pass' + 'word = <redacted>') }))
$patch = "*** Begin Patch`n*** Add File: workflow-runs/r/05.md`n+leaked $tok`n*** End Patch"
Expect 'apply_patch into workflow-runs w/ token denied' $true (Run-Guard $wf (New-VsPayload 'apply_patch' @{ input = $patch })) 'secret'

Write-Host "== .env protection =="
Expect 'read_file .env denied'                        $true (Run-Guard $wf (New-VsPayload 'read_file' @{ filePath = "$proj\.env"; startLine = 1; endLine = 5 })) '.env'
Expect 'CLI view .env.local denied'                   $true (Run-Guard $wf (New-CliPayload 'view' @{ path = "$proj\.env.local" })) '.env'
Expect 'file:// uri .env denied'                      $true (Run-Guard $wf (New-VsPayload 'read_file' @{ filePath = 'file:///c%3A/x/.env' })) '.env'
Expect 'create_file .env denied'                      $true (Run-Guard $wf (New-VsPayload 'create_file' @{ filePath = "$proj\.env"; content = 'A=1' })) '.env'
Expect 'environment.md allowed'                       $false (Run-Guard $wf (New-VsPayload 'read_file' @{ filePath = "$proj\environment.md" }))
Expect 'README.md read allowed'                       $false (Run-Guard $wf (New-VsPayload 'read_file' @{ filePath = "$proj\README.md" }))

Write-Host "== Robustness =="
Expect 'empty input allowed'                          $false (Run-Guard $wf @{})
Expect 'unknown tool allowed'                         $false (Run-Guard $wf (New-VsPayload 'semantic_search' @{ query = 'x' }))
Expect 'shell tool ignored by workflow-guard'         $false (Run-Guard $wf (New-VsPayload 'run_in_terminal' @{ command = 'git status' }))
Expect 'non-shell tool ignored by bash-guard'         $false (Run-Guard $bg (New-VsPayload 'create_file' @{ filePath = 'x'; content = 'git push' }))

Write-Host "== Publishing (no run approval) =="
Remove-Item -LiteralPath "$proj\workflow-runs\.active" -Force
Expect 'git push denied, no run (VS Code)'            $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push -u origin story/us-1-x' })) 'final gate'
Expect 'git push denied, no run (CLI powershell)'     $true (Run-Guard $bg (New-CliPayload 'powershell' @{ command = 'git push origin main' })) 'final gate'
Expect 'gh pr create denied, no run'                  $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'gh pr create --repo Divyam2585/Copilot_Capstone --base main --title T' })) 'final gate'
Expect 'git remote add denied, no run'                $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git remote add origin https://github.com/x/y.git' })) 'final gate'
Expect 'gh auth status allowed'                       $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'gh auth status' }))
Expect 'gh pr view allowed'                           $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'gh pr view 3 --json labels' }))
Expect 'git status allowed'                           $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git status -sb' }))
Expect 'git config read allowed'                      $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git config user.name' }))
Expect 'git config write denied'                      $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git config user.name Someone' })) 'Git config'
Expect 'git config --local write denied (CLI bash)'   $true (Run-Guard $bg (New-CliPayload 'bash' @{ command = 'git config --local demo.test x' })) 'Git config'
Expect 'type .env denied'                             $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'type .env' })) '.env'
Expect 'cat .env.local denied'                        $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'cat ./.env.local' })) '.env'

Write-Host "== Publishing (final approved, publish authorized) =="
$allOk = @{ requirements = $true; architecture = $true; 'design-review' = $true; plan = $true; review = $true; final = $true }
$null = Set-Run $allOk $true 'US-1'
Expect 'git push story branch allowed'                $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push -u origin story/us-1-add-thing' }))
Expect 'git push story branch allowed (CLI)'          $false (Run-Guard $bg (New-CliPayload 'powershell' @{ command = 'git push -u origin story/us-1-add-thing' }))
Expect 'git push other story denied'                  $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push -u origin story/us-2-other' })) 'only'
Expect 'git push main denied'                         $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push origin main' })) 'only'
Expect 'git push --force denied'                      $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push --force origin story/us-1-add-thing' })) 'only'
Expect 'chained push denied'                          $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push -u origin story/us-1-add-thing && echo ok' })) 'without chaining'
$create = 'gh pr create --repo Divyam2585/Copilot_Capstone --base main --head story/us-1-add-thing --title "Add thing" --body-file target/pr-body.md --label ai-generated'
Expect 'gh pr create right repo allowed'              $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = $create }))
Expect 'gh pr create other repo denied'               $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = $create.Replace('Divyam2585/Copilot_Capstone', 'someone/else') })) 'limited to'
Expect 'gh pr create wrong base denied'               $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = $create.Replace('--base main', '--base dev') })) 'limited to'
$noPub = Set-Run $allOk $false 'US-1'
Expect 'final approved but not authorized: denied'    $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push -u origin story/us-1-add-thing' })) 'not authorized'

Write-Host "== Roles =="
$null = Set-Run $allOk $true 'US-1'
Expect 'nopublish role: git push denied even when authorized' $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push -u origin story/us-1-add-thing' }) 'nopublish') 'only by the orchestrator'
Expect 'nopublish via agent_type sdlc-pr: gh denied'  $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = $create } 'sdlc-pr')) 'only by the orchestrator'
Expect 'nopublish via agent_type: git commit allowed' $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git commit -m "x"' } 'sdlc-pr'))
Expect 'orchestrator agent_type: push still allowed'  $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git push -u origin story/us-1-add-thing' } 'sdlc-orchestrator'))
Expect 'review role: git diff allowed'                $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git diff --stat' }) 'review')
Expect 'review role: git log allowed (CLI)'           $false (Run-Guard $bg (New-CliPayload 'bash' @{ command = 'git log --oneline -5' }) 'review')
Expect 'review role: build denied'                    $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = '.\mvnw.cmd -B test' }) 'review') 'read-only git'
Expect 'review role: pipe denied'                     $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git diff | more' }) 'review') 'single read-only'
Expect 'review via agent_type sdlc-code-review: rm denied' $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'rm -rf x' } 'sdlc-code-review')) 'code review'
Expect 'verify role: mvnw verify allowed'             $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'cd todo-app; .\mvnw.cmd -B verify' }) 'verify')
Expect 'verify role: build script allowed'            $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'powershell -File scripts/test-e2e.ps1' }) 'verify')
Expect 'verify role: rm denied'                       $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'rm -rf todo-app/src' }) 'verify') 'read-only role'
Expect 'verify role: redirect denied'                 $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'echo x > file.txt' }) 'verify') 'redirection'
Expect 'verify role: git commit denied'               $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'git commit -am x' }) 'verify') 'read-only role'
Expect 'verify role: npm install denied'              $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'npm install' }) 'verify') 'read-only role'
Expect 'verify role: remote download denied'          $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'curl https://example.com/x' }) 'verify') 'downloads'
Expect 'verify role: localhost call allowed'          $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'curl http://localhost:8081/api/tasks/recent?limit=3' }) 'verify')
Expect 'verify via agent_type sdlc-verification: rm denied' $true (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'del file.txt' } 'sdlc-verification')) 'read-only role'
Expect 'no role: rm allowed (global hook only)'       $false (Run-Guard $bg (New-VsPayload 'run_in_terminal' @{ command = 'rm tmp.txt' }))

Write-Host ""
Write-Host "RESULT: $script:pass passed, $script:fail failed"
Remove-Item -LiteralPath $proj -Recurse -Force
if ($script:fail -gt 0) { exit 1 }
