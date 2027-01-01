# Run with Windows PowerShell. All invocations use the non-mutating preview.
$ErrorActionPreference = 'Stop'
$optimizer = Join-Path $PSScriptRoot '..\Scripts\OptimizeWindows.ps1'
$full = & $optimizer -Preview
$skip = & $optimizer -Preview -SkipDiskCleanup
$oneDrive = & $optimizer -Preview -OneDriveOnly

if ($full | Group-Object | Where-Object Count -gt 1) { throw 'Duplicate actions' }
foreach ($service in 'DiagTrack', 'dmwappushservice') {
    if ($full -notcontains "Service $service -> Disabled" -or $full -contains "Service $service -> Manual") {
        throw "Conflicting telemetry policy for $service"
    }
}
$cleanup = 'Run Disk Cleanup', 'Clean temporary files'
foreach ($step in $cleanup) {
    if ($full -notcontains $step -or $skip -contains $step) { throw "Cleanup switch failed for $step" }
}
if (Compare-Object ($full | Where-Object { $_ -notin $cleanup }) $skip) {
    throw 'Skipping Disk Cleanup changed unrelated operations'
}
if ($oneDrive -notcontains 'Uninstall OneDrive desktop client' -or
    $oneDrive -notcontains 'Remove OneDrive Store packages' -or
    $oneDrive -notcontains 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive | DisableFileSyncNGSC | DWord | 1' -or
    ($oneDrive -notmatch 'OneDrive') -or
    (Compare-Object ($full -match 'OneDrive') $oneDrive)) {
    throw 'OneDrive removal differs across entry points'
}
if (Select-String -Path $optimizer -Pattern 'Checkpoint-Computer|Enable-ComputerRestore|SystemRestorePointCreationFrequency') {
    throw 'Restore points must be managed by ClearGlass'
}
"Passed. $($full.Count) actions previewed."
$selected = & $optimizer -Preview -NeverNotify -SkipDiskCleanup
$isolated = & $optimizer -Preview -NeverNotify -OneDriveOnly
$delta = @(Compare-Object $skip $selected | ForEach-Object InputObject)
if ($delta.Count -ne 2 -or (Compare-Object $oneDrive $isolated)) { throw 'Unexpected UAC scope' }
foreach ($name in 'ConsentPromptBehaviorAdmin','PromptOnSecureDesktop') {
    if ($delta -notcontains "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System | $name | DWord | 0" -or
        ($full -match $name)) { throw "Unexpected UAC preference: $name" }
}
