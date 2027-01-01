# Source-only regression checks. No ClearGlass code or optimization script is executed.
param([string]$WinForgePath)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
function Read-Source([string]$Path) {
    Get-Content (Join-Path $root $Path) -Raw
}

foreach ($file in Get-ChildItem (Join-Path $root Scripts) -Filter '*.ps1') {
    $errors = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
    if ($errors) { throw "$file - $errors" }
}

$main = Read-Source 'MainWindow.xaml.cs'
$run = [regex]::Match($main, '(?s)private async void OnClearGlassClick.*?\r?\n        }').Value
$theme = [regex]::Match($main, '(?s)private async void OnClearGlassThemeClick.*?\r?\n        }').Value
if ($theme.IndexOf('ApplySettingsReliableAsync') -lt 0 -or
    $theme.IndexOf('await TranslucentTBService.ApplyAsync()') -lt $theme.IndexOf('ApplySettingsReliableAsync') -or
    [regex]::Matches($main, 'TranslucentTBService\.ApplyAsync').Count -ne 2 -or
    $theme -match 'OptimizeWindows|RemoveWindows|OnClearGlassClick') {
    throw 'Standalone theme must apply TranslucentTB once after theme settings without running cleanup'
}
$themeService = Read-Source 'Services/ThemeService.cs'
$windowsApi = Read-Source 'Services/Native/WindowsApi.cs'
if ($windowsApi -match '\bSendMessage\s*\(' -or
    $windowsApi -notmatch 'SendMessageTimeout\(allWindows, WM_SETTINGCHANGE' -or
    $themeService -notmatch 'Task.Run\(BroadcastThemeChange, cancellationToken\)\s*\.WaitAsync\(' -or
    [regex]::Matches($themeService, 'await BroadcastThemeChangeAsync\(cancellationToken\)').Count -ne 2) {
    throw 'Both theme notifications must yield the UI thread and bound the wait before TranslucentTB'
}
$preset = $themeService.Substring($themeService.IndexOf('Task<ThemeApplicationResult> ApplySettingsReliableAsync'))
$beforeModeCheck = $preset.Substring(0, $preset.IndexOf('if (settings.IsDarkMode != IsDarkMode)'))
if (!$beforeModeCheck.Contains('ApplyPresetPreference(RegistryHelper.DesktopPath, "AutoColorization", 1,') -or
    $beforeModeCheck -notmatch 'IsWindowsVersionAtLeast\(10, 0, 26100\)\)\s*\{\s*results\.Add\(ApplyPresetPreference\(RegistryHelper\.StartMenuPath, "StartMenuSize", 1,' -or
    [regex]::Matches($themeService, '"AutoColorization"|"StartMenuSize"').Count -ne 2) {
    throw 'Only the preset should apply automatic accent and small Start, including when dark mode is already active'
}
$last = -1
foreach ($step in 'CreateRestorePoint(', 'OptimizeWindows(cleanup, deferSearchToTheme: true, neverNotify: neverNotify)',
                  'RemoveWindowsAIOnlySilent(', 'RemoveWindowsBloatwareForFullRun(',
                  'RemoveEdgeForFullRun', 'ClearStartMenuForFullRun', 'EnsureGameBar.ps1', 'ApplyClearGlassThemeSilent(',
                  'TranslucentTBService.ApplyAsync') {
    $index = $run.IndexOf($step)
    if ($index -le $last -or $index -ne $run.LastIndexOf($step)) { throw "Missing, repeated or misplaced step $step" }
    $last = $index
}
if ($run -match 'Reinstall|ApplyAllTweaks|MessageBox|ShowDialog|ShowOptimizationWarning' -or $run -notmatch 'if \(restore\)') { throw 'Unexpected full run path' }

$window = Read-Source 'MainWindow.xaml'
if (!$window.Contains('x:Name="UninstallAfterRunCheckBox" IsChecked="False"') -or
    $run.IndexOf('SelfUninstallService.ShouldUninstall(') -le $last -or
    $run -notmatch 'if \(SelfUninstallService.ShouldUninstall\(uninstallAfterRun, completed, count, failures.Count\)\)\s*\{\s*try\s*\{\s*SelfUninstallService.Start\(\);' -or
    [regex]::Matches($main, 'SelfUninstallService\.Start\(').Count -ne 1) {
    throw 'Auto-uninstall must be opt-in and guarded after the last full-run step'
}

$service = Read-Source 'Services/BloatwareService.cs'
$fullCleanup = [regex]::Match($service, '(?s)public async Task RemoveWindowsBloatwareForFullRun.*?\r?\n        }').Value
foreach ($required in '-SkipRestorePoint', '-Unattended', '_sessionEssentialApps', 'Microsoft.XboxGamingOverlay', 'Microsoft.DesktopAppInstaller') {
    if (!$fullCleanup.Contains($required)) { throw "Missing cleanup guard $required" }
}
if ($run.IndexOf('ThrowIfCancellationRequested') -lt 0 -or
    $run.IndexOf('ThrowIfCancellationRequested') -gt $run.IndexOf('CreateRestorePoint(')) {
    throw 'Countdown must be cancelable before changes'
}
$unattended = [regex]::Match($service, '(?s)public async Task RemoveWindowsBloatwareForFullRun.*?(?=private bool AskUserAboutStartMenuClearing)').Value
if (!$unattended -or $unattended -match 'MessageBox|ShowWarning|ShowError' -or
    !$unattended.Contains('"-Force", "-Silent"') -or !$unattended.Contains('"-DeferExplorerRestart"')) {
    throw 'Unattended cleanup must skip prompts and defer the shell restart'
}
$gameBar = Read-Source 'Scripts/EnsureGameBar.ps1'
$taskbar = Read-Source 'Scripts/EnsureTranslucentTB.ps1'
if (!$service.Contains('28017CharlesMilette.TranslucentTB')) { throw 'Cleanup may remove TranslucentTB' }
foreach ($required in '9PF4KZ2VN4W9', 'msstore', '--silent', '--disable-interactivity', 'StartupTask') {
    if (!$taskbar.Contains($required)) { throw "Missing TranslucentTB setup: $required" }
}
foreach ($required in 'Microsoft.XboxGamingOverlay','9NZKPSTSNW4P','--silent','--disable-interactivity','if (Test-GameBar) { exit 0 }','exit 4') {
    if (!$gameBar.Contains($required)) { throw "Missing Game Bar verification: $required" }
}
if ($gameBar -match 'Read-Host|ms-windows-store:|MessageBox') { throw 'Game Bar requires input' }
$runner = Read-Source 'Services/FullRunScript.cs'
if (!$runner.Contains('"-NonInteractive"') -or $runner.Contains('runas')) { throw 'Interactive full run script' }
$cleanup = Read-Source 'Scripts/RemoveBloatware.ps1'
if ($cleanup -match 'Stop-Process.*explorer|Get-Process -Name explorer' -or
    [regex]::Matches($cleanup, '(?im)^\s*Remove-AppxPackage\b').Count -ne 1) { throw 'Duplicate cleanup operations' }

$ai = Read-Source 'Scripts/RemoveWindowsAi.ps1'
$optimizationService = Read-Source 'Services/OptimizationService.cs'
if (!$optimizationService.Contains('"RemoveWindowsAi.ps1"), "-Silent"') -or
    !$ai.Contains('if ($Silent) { throw }') -or
    ($ai -replace '(?s)if \(!\$Silent\) \{[^{}]*\}', '') -match 'MessageBox') {
    throw 'AI removal cannot prompt during a full run'
}
if ($ai -match 'Set-ExecutionPolicy|/v .ExecutionPolicy.') { throw 'Persistent execution policy change' }
foreach ($name in 'DisableAIDataAnalysis','DisableSearchBoxSuggestions') {
    if ($ai -notmatch "Get-ItemPropertyValue .* -Name $name .* -ne 1") { throw "Missing policy guard $name" }
}
$optimizer = Read-Source 'Scripts/OptimizeWindows.ps1'
if ($optimizer -notmatch '(?s)if \(!\$DeferSearchToTheme\) \{\s*Set-Preferences [^\n]+SearchboxTaskbarMode' -or
    $optimizer -match 'Checkpoint-Computer|Enable-ComputerRestore') { throw 'Unexpected optimizer side effects' }

# Compare registry identity, type and value without evaluating the downloaded file.
$writes = @{}
foreach ($group in [regex]::Matches($optimizer, "(?s)Set-Preferences '([^']+)' @\{(.*?)\}")) {
    foreach ($item in [regex]::Matches($group.Groups[2].Value, "(?m)^\s*'([^']+)' = ('[^']*'|\d+)")) {
        $key = $group.Groups[1].Value + '|' + $item.Groups[1].Value
        if ($writes.ContainsKey($key)) { throw "Duplicate preference $key" }
        $writes[$key] = $item.Groups[2].Value
    }
}
if ($WinForgePath) {
    $original = Get-Content -LiteralPath $WinForgePath -Raw
    $rows = [regex]::Matches($original, 'Set-ItemProperty -Path "([^"]+)" -Name "([^"]+)" -Value ("[^"]*"|\d+) -Type (String|DWord)')
    if (!$rows.Count -or $rows.Count -ne [regex]::Matches($original,'Set-ItemProperty').Count) { throw 'Unsupported WinForge syntax' }
    $unique = @{}
    foreach ($row in $rows) {
        $path,$name,$value,$type = $row.Groups[1..4].Value
        $key = "$path|$name"
        $unique[$key] = $true
        if ($name -eq 'Start' -and $value -eq '4' -and $path -match '\\Services\\(DiagTrack|dmwappushservice)$') {
            $serviceName = $Matches[1]
            if ($optimizer -notmatch "(?m)^ +\u0024telemetry = .*'$serviceName'" -or
                $optimizer -notmatch 'if \(\$service -in \$telemetry\) \{ .Disabled.') { throw "Service mismatch $key" }
            continue
        }
        $expected = if ($type -eq 'String') { "'" + $value.Trim('"') + "'" } else { $value }
        if ($writes[$key] -cne $expected) { throw "WinForge mismatch $key" }
    }
    # Check subsequent literal registry writes against the WinForge identities, expanding both AI hives.
    $overlaps = @()
    foreach ($add in [regex]::Matches($ai, 'Reg\.exe add [''"]([^''"]+)[''"] /v ''([^'']+)'' /t (\w+) /d ''([^'']*)''')) {
        $path,$name,$type,$data = $add.Groups[1..4].Value
        $paths = if ($path.StartsWith('$hive')) { $path.Replace('$hive','HKLM'), $path.Replace('$hive','HKCU') } else { $path }
        foreach ($p in $paths) {
            $key = ($p -replace '^(HKLM|HKCU)\\', '$1:\') + '|' + $name
            if ($unique.ContainsKey($key)) {
                if ($name -notin 'DisableAIDataAnalysis','DisableSearchBoxSuggestions' -or
                    $type -ne 'REG_DWORD' -or $writes[$key] -ne $data) { throw "AI override $key" }
                $overlaps += $key
            }
        }
    }
    if ($overlaps.Count -ne 3) { throw "Review AI policy overlap: $overlaps" }
    foreach ($source in 'Scripts/RemoveBloatware.ps1','Scripts/RemoveEdge.ps1','Scripts/ClearStartMenu.ps1',
                          'Services/ThemeService.cs','Services/Features/TaskbarService.cs',
                          'Services/Features/DesktopIconsService.cs','Services/Features/WallpaperService.cs') {
        $text = Read-Source $source
        if ($source.EndsWith('.cs')) {
            # Only inspect writes. UI status strings also contain words like "Hidden".
            $text = [regex]::Matches($text, '(?s)(?:RegistryHelper\.Set\w+|ApplyPresetPreference)\([^;]+;').Value -join "`n"
        }
        foreach ($key in $unique.Keys) {
            $name = $key.Split('|')[-1]
            if ($name -in 'Start','Enabled','Disabled','Flags','(Default)') { continue }
            if ($text -match ('[''"]' + [regex]::Escape($name) + '[''"]')) { throw "Review possible override of $key in $source" }
        }
    }
    "Matched $($rows.Count) WinForge entries across $($unique.Count) unique settings."
}
'Full run source checks passed.'
