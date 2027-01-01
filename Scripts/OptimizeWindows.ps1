[CmdletBinding()]
param(
    [switch]$SkipDiskCleanup,
    [switch]$OneDriveOnly,
    [switch]$DeferSearchToTheme,
    [switch]$NeverNotify,
    [switch]$Preview
)

# ClearGlass owns confirmation and restore points. Preview enumerates the plan without running actions.
$ErrorActionPreference = 'Stop'
$failures = [System.Collections.Generic.List[string]]::new()
$minorWarnings = [System.Collections.Generic.List[string]]::new()

function Invoke-Change([string]$Label, [scriptblock]$Action, [switch]$Optional) {
    if ($Preview) {
        return $Label
    }
    Write-Host $Label
    try {
        & $Action
    } catch {
        $message = "$Label - $($_.Exception.Message)"
        if ($Optional -and ($_.Exception -is [UnauthorizedAccessException] -or
                            $_.Exception -is [System.Security.SecurityException] -or
                            $_.CategoryInfo.Category -eq 'PermissionDenied')) {
            $minorWarnings.Add($message)
        } else {
            $failures.Add($message)
        }
        Write-Warning $message
    }
}

function Set-Preferences([string]$Path, [hashtable]$Values, [switch]$Optional) {
    foreach ($name in $Values.Keys) {
        $value = $Values[$name]
        $type = if ($value -is [string]) { 'String' } else { 'DWord' }
        Invoke-Change "$Path | $name | $type | $value" {
            if (!(Test-Path -LiteralPath $Path)) {
                New-Item -Path $Path -Force | Out-Null
            }
            Set-ItemProperty -LiteralPath $Path -Name $name -Value $value -Type $type -Force
        } -Optional:$Optional
    }
}

function Get-OneDriveClient {
    foreach ($folder in @("$env:LOCALAPPDATA\Microsoft\OneDrive", "$env:ProgramFiles\Microsoft OneDrive",
                          "${env:ProgramFiles(x86)}\Microsoft OneDrive")) {
        if (Test-Path -LiteralPath "$folder\OneDrive.exe") { $folder }
    }
}

# Use the product uninstaller. Never delete a sync directory or its contents.
Invoke-Change 'Uninstall OneDrive desktop client' {
    if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
        $winget = Start-Process -FilePath winget.exe -PassThru -NoNewWindow -ErrorAction SilentlyContinue -ArgumentList @(
            'uninstall', '--id', 'Microsoft.OneDrive', '--exact', '--silent',
            '--disable-interactivity', '--accept-source-agreements'
        )
        if ($winget -and !$winget.WaitForExit(120000)) { throw 'OneDrive uninstall is still pending.' }
    }
    foreach ($folder in Get-OneDriveClient) {
        $setup = Get-ChildItem -Path "$folder\*\OneDriveSetup.exe", "$env:SystemRoot\System32\OneDriveSetup.exe",
            "$env:SystemRoot\SysWOW64\OneDriveSetup.exe" -File -ErrorAction SilentlyContinue |
            Where-Object {
                $signature = Get-AuthenticodeSignature -LiteralPath $_.FullName
                $signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match 'O=Microsoft Corporation,'
            } | Select-Object -First 1
        if (!$setup) { continue }
        $arguments = if ($folder -eq "$env:LOCALAPPDATA\Microsoft\OneDrive") { '/uninstall' } else { '/allusers /uninstall' }
        $process = Start-Process -FilePath $setup.FullName -ArgumentList $arguments -PassThru
        if (!$process.WaitForExit(120000)) { throw 'OneDrive setup did not finish within two minutes.' }
    }
    $uninstallKeys = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                     'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                     'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $registered = Get-ItemProperty -Path $uninstallKeys -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -eq 'Microsoft OneDrive' }
    if ($registered) { throw 'Microsoft OneDrive is still registered as installed.' }
    $remaining = Get-OneDriveClient
    if ($remaining) { throw "OneDrive still installed in $remaining" }
}
Invoke-Change 'Remove OneDrive Store packages' {
    $names = 'Microsoft.OneDrive', 'Microsoft.MicrosoftSkyDrive'
    Get-AppxPackage -AllUsers | Where-Object { $_.Name -in $names } |
        ForEach-Object { Remove-AppxPackage -Package $_.PackageFullName -AllUsers }
    Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -in $names } |
        ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName | Out-Null }
}
Invoke-Change 'Remove OneDrive startup entries' {
    foreach ($root in 'HKCU:', 'HKLM:') {
        $run = "$root\Software\Microsoft\Windows\CurrentVersion\Run"
        if (Get-ItemProperty -LiteralPath $run -Name OneDrive -ErrorAction SilentlyContinue) {
            Remove-ItemProperty -LiteralPath $run -Name OneDrive
        }
    }
}
Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' @{
    DisableFileSyncNGSC = 1
    DisablePersonalSync = 1
}

function Optimize-Windows {
    # Combined WinForge privacy settings, desktop tweaks and ClearGlass preferences.
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' @{
        'Enabled' = 0
    }
    Set-Preferences 'HKCU:\Control Panel\International\User Profile' @{
        'HttpAcceptLanguageOptOut' = 1
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' @{
        'Start_TrackProgs' = 0
        'HideFileExt' = 0
        'TaskbarMn' = 0
        'EnableSnapBar' = 0
        'EnableSnapAssistFlyout' = 0
        'Hidden' = 1
        'LaunchTo' = 1
        'AutoCheckSelect' = 0
        'TaskbarRightClickMenu' = 1
    } -Optional
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' @{
        'SubscribedContent-338393Enabled' = 0
        'SubscribedContent-353694Enabled' = 0
        'SubscribedContent-353696Enabled' = 0
        'SystemPaneSuggestionsEnabled' = 0
        'SoftLandingEnabled' = 0
        'SubscribedContent-310093Enabled' = 0
        'SilentInstalledAppsEnabled' = 0
        'ContentDeliveryAllowed' = 0
        'OemPreInstalledAppsEnabled' = 0
        'PreInstalledAppsEnabled' = 0
        'PreInstalledAppsEverEnabled' = 0
        'SubscribedContent-338389Enabled' = 0
        'RotatingLockScreenOverlayEnabled' = 0
        'RotatingLockScreenEnabled' = 0
        'SubscribedContent-338387Enabled' = 0
        'ShowSyncProviderNotifications' = 0
    } -Optional
    Set-Preferences 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' @{
        'HasAccepted' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Personalization\Settings' @{
        'AcceptedPrivacyPolicy' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\InputPersonalization' @{
        'RestrictImplicitInkCollection' = 1
        'RestrictImplicitTextCollection' = 1
    }
    Set-Preferences 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore' @{
        'HarvestContacts' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Input\TIPC' @{
        'Enabled' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput' @{
        'AllowLinguisticDataCollection' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports' @{
        'PreventHandwritingErrorReports' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' @{
        'AllowTelemetry' = 0
        'DoNotShowFeedbackNotifications' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' @{
        'MaxTelemetryAllowed' = 1
        'AllowTelemetry' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack' @{
        'ShowedToastAtLevel' = 1
        'DiagTrackAuthorization' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' @{
        'TailoredExperiencesWithDiagnosticDataEnabled' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Siuf\Rules' @{
        'NumberOfSIUFInPeriod' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' @{
        'LetAppsGetDiagnosticInfo' = 2
        'LetAppsAccessLocation' = 2
        'LetAppsAccessAccountInfo' = 2
        'LetAppsAccessContacts' = 2
        'LetAppsAccessCalendar' = 2
        'LetAppsAccessPhone' = 2
        'LetAppsAccessCallHistory' = 2
        'LetAppsAccessEmail' = 2
        'LetAppsAccessTasks' = 2
        'LetAppsAccessMessaging' = 2
        'LetAppsSyncWithDevices' = 2
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows' @{
        'CEIPEnable' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' @{
        'AITEnable' = 0
        'DisableInventory' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting' @{
        'Disabled' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' @{
        'Disabled' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' @{
        'EnableActivityFeed' = 0
        'PublishUserActivities' = 0
        'UploadUserActivities' = 0
        'AllowCrossDeviceClipboard' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' @{
        'IsMSACloudSearchEnabled' = 0
        'IsAADCloudSearchEnabled' = 0
        'IsDeviceSearchHistoryEnabled' = 0
        'IsDynamicSearchBoxEnabled' = 0
    }
    Set-Preferences 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' @{
        'DisableSearchBoxSuggestions' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' @{
        'DisableWebSearch' = 1
        'ConnectedSearchUseWeb' = 0
        'AllowCortana' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' @{
        'DisableLocation' = 1
        'DisableLocationScripting' = 1
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\VoiceActivation\UserPreferenceForAllApps' @{
        'AgentActivationOnLockScreenEnabled' = 0
        'AgentActivationEnabled' = 0
    }
    Set-Preferences 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance' @{
        'fAllowToGetHelp' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers' @{
        'DisableAutoplay' = 1
    }
    Set-Preferences 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' @{
        'DisableWindowsSpotlightFeatures' = 1
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' @{
        'ScoobeSystemSettingEnabled' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' @{
        'DisableWindowsConsumerFeatures' = 1
        'DisableSoftLanding' = 1
        'DisableCloudOptimizedContent' = 1
    }
    Set-Preferences 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' @{
        'DisableAIDataAnalysis' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' @{
        'DisableAIDataAnalysis' = 1
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' @{
        'DODownloadMode' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Microsoft\WcmSvc\wifinetworkmanager\config' @{
        'AutoConnectAllowedOEM' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' @{
        'AllowNewsAndInterests' = 0
    } -Optional
    Set-Preferences 'HKCU:\Control Panel\Desktop\WindowMetrics' @{
        'MinAnimate' = '0'
    } -Optional
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' @{
        'StartupDelayInMSec' = 0
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' @{
        'ShowRecent' = 0
        'ShowFrequent' = 0
    }
    Set-Preferences 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' @{
        '(Default)' = ''
    }
    Set-Preferences 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' @{
        'TaskbarEndTask' = 1
    } -Optional
    Set-Preferences 'HKCU:\Control Panel\Mouse' @{
        'MouseSpeed' = '0'
        'MouseThreshold1' = '0'
        'MouseThreshold2' = '0'
    }
    Set-Preferences 'HKCU:\Control Panel\Accessibility\StickyKeys' @{
        'Flags' = '506'
    }
    Set-Preferences 'HKCU:\Control Panel\Accessibility\Keyboard Response' @{
        'Flags' = '122'
    }
    Set-Preferences 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' @{
        'ActiveHoursStart' = 6
        'ActiveHoursEnd' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' @{
        'AllowGameDVR' = 0
    }
    Set-Preferences 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Sensor\Overrides\{BFA794E4-F964-4FDB-90F6-51056BFE4B44}' @{
        'SensorPermissionState' = 0
    }
    Set-Preferences 'HKLM:\SYSTEM\CurrentControlSet\Services\lfsvc\Service\Configuration' @{
        'Status' = 0
    }
    Set-Preferences 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search' @{
        'BingSearchEnabled' = 0
        'CortanaConsent' = 0
        'AllowSearchToUseLocation' = 0
        'AllowCortana' = 0
    }

    if (!$DeferSearchToTheme) {
        Set-Preferences 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search' @{ SearchboxTaskbarMode = 1 }
    }

    Invoke-Change 'Disable hibernation' {
        powercfg.exe /hibernate off
        if ($LASTEXITCODE) { throw "powercfg exited with $LASTEXITCODE" }
    }
    Invoke-Change 'Disable Storage Sense' {
        $policy = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'
        if (Test-Path -LiteralPath $policy) { Remove-Item -LiteralPath $policy -Recurse }
    }
    Invoke-Change 'Disable PowerShell telemetry' {
        [Environment]::SetEnvironmentVariable('POWERSHELL_TELEMETRY_OPTOUT', '1', 'Machine')
    }
    Invoke-Change 'Disable Recall if installed' {
        $recall = 'HKLM:\SOFTWARE\Microsoft\ReCall'
        if (Test-Path -LiteralPath $recall) {
            Set-ItemProperty -LiteralPath $recall -Name Enabled -Value 0 -Type DWord -Force
        }
    }

    # Use the service manager instead of creating registry entries for absent services.
    $telemetry = 'DiagTrack', 'dmwappushservice'
    $manual = 'lfsvc', 'MapsBroker', 'NetTcpPortSharing', 'RemoteAccess', 'RemoteRegistry',
              'SharedAccess', 'TrkWks', 'WbioSrvc', 'WMPNetworkSvc', 'WSearch'
    foreach ($service in ($telemetry + $manual)) {
        $mode = if ($service -in $telemetry) { 'Disabled' } else { 'Manual' }
        Invoke-Change "Service $service -> $mode" {
            if (Get-Service -Name $service -ErrorAction SilentlyContinue) {
                Set-Service -Name $service -StartupType $mode
                Stop-Service -Name $service -Force
            }
        }
    }

    if ($NeverNotify) {
        Set-Preferences "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" @{
            ConsentPromptBehaviorAdmin = 0
            PromptOnSecureDesktop = 0
        }
    }

    if (!$SkipDiskCleanup) {
        Invoke-Change 'Clean temporary files' {
            foreach ($directory in "$env:SystemRoot\Temp", $env:TEMP) {
                Get-ChildItem -LiteralPath $directory -File -Force |
                    Remove-Item -Force -ErrorAction SilentlyContinue
            }
        }
        Invoke-Change 'Run Disk Cleanup' {
            $cleanup = Start-Process -FilePath cleanmgr.exe -ArgumentList '/sagerun:1' -Wait -PassThru
            if ($cleanup.ExitCode) { throw "Disk Cleanup exited with $($cleanup.ExitCode)" }
        }
    }
}

if (!$OneDriveOnly) { Optimize-Windows }

if ($failures.Count -or $minorWarnings.Count) {
    $logs = Join-Path $env:LOCALAPPDATA 'ClearGlass\Logs'
    New-Item -ItemType Directory -Force -Path $logs | Out-Null
    $logFile = Join-Path $logs 'Optimization.log'
    if ($minorWarnings.Count) {
        @("$(Get-Date -Format s) - Optional settings skipped") + $minorWarnings |
            Add-Content -LiteralPath $logFile
    }
    if ($failures.Count) {
        @("$(Get-Date -Format s) - Optimization failures") + $failures |
            Add-Content -LiteralPath $logFile
        exit 2
    }
    exit 3
}
