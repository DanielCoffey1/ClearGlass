param([switch]$SkipRestorePoint, [switch]$Unattended)

# Suppress warnings
$ProgressPreference = 'SilentlyContinue'
$WarningPreference = 'SilentlyContinue'

if (-not $SkipRestorePoint) {
    Write-Host 'Creating system restore point...' -ForegroundColor Cyan
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $name = 'SystemRestorePointCreationFrequency'
    $previous = Get-ItemPropertyValue -Path $key -Name $name -ErrorAction SilentlyContinue
    try {
        Set-ItemProperty -Path $key -Name $name -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
        Enable-ComputerRestore -Drive 'C:\' -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description 'Before ClearGlass Bloatware Removal' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        Write-Host 'Restore point created successfully' -ForegroundColor Green
    } catch {
        Write-Host 'Could not create restore point. Continuing with bloatware removal...' -ForegroundColor Yellow
    } finally {
        if ($null -eq $previous) {
            Remove-ItemProperty -Path $key -Name $name -ErrorAction SilentlyContinue
        } else {
            Set-ItemProperty -Path $key -Name $name -Value $previous -Type DWord -Force
        }
    }
}

# Check for McAfee and remove it
Write-Host 'Checking for McAfee products...' -ForegroundColor Cyan

# Method 1: Check using WMI
# Take one inventory for both product checks.
$installedProducts = Get-WmiObject -Class Win32_Product
$mcafeeProducts = $installedProducts | Where-Object { $_.Name -like '*McAfee*' }

# Method 2: Check Program Files directories
$programFiles = [Environment]::GetFolderPath('ProgramFiles')
$programFilesX86 = [Environment]::GetFolderPath('ProgramFilesX86')

$mcafeePaths = @(
    "$programFiles\McAfee",
    "$programFilesX86\McAfee",
    "$programFiles\Common Files\McAfee",
    "$programFilesX86\Common Files\McAfee"
)

# Method 3: Check registry uninstall keys
$uninstallKeys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
)

$mcafeeFound = $false

# Check WMI results
if ($mcafeeProducts) {
    $mcafeeFound = $true
    Write-Host 'McAfee products found via WMI. Attempting removal...' -ForegroundColor Yellow
    foreach ($product in $mcafeeProducts) {
        try {
            Write-Host "Removing $($product.Name)..." -ForegroundColor Cyan
            $product.Uninstall()
            Write-Host "Successfully removed $($product.Name)" -ForegroundColor Green
        } catch {
            Write-Host "Failed to remove $($product.Name): $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

# Check Program Files
foreach ($path in $mcafeePaths) {
    if (Test-Path $path) {
        $mcafeeFound = $true
        Write-Host "Found McAfee installation at: $path" -ForegroundColor Yellow
        
        # Look for uninstaller executables
        $uninstallers = Get-ChildItem -Path $path -Recurse -Include @('uninst.exe', 'uninstall.exe', 'mcuninstall.exe', 'FWUninstaller.exe') -ErrorAction SilentlyContinue
        foreach ($uninstaller in $uninstallers) {
            try {
                Write-Host "Running uninstaller: $($uninstaller.FullName)" -ForegroundColor Cyan
                Start-Process -FilePath $uninstaller.FullName -ArgumentList '/SILENT' -Wait
                Write-Host 'Uninstaller completed' -ForegroundColor Green
            } catch {
                Write-Host "Failed to run uninstaller: $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }
}

# Check registry uninstall keys
foreach ($key in $uninstallKeys) {
    if (Test-Path $key) {
        Get-ChildItem $key | ForEach-Object {
            $uninstallString = $null
            try {
                $uninstallString = (Get-ItemProperty -Path $_.PSPath).UninstallString
                $displayName = (Get-ItemProperty -Path $_.PSPath).DisplayName
                
                if ($displayName -like '*McAfee*' -and $uninstallString) {
                    $mcafeeFound = $true
                    Write-Host "Found McAfee product in registry: $displayName" -ForegroundColor Yellow
                    
                    # Extract the executable path and any arguments
                    if ($uninstallString -match '^"([^"]+)"(.*)') {
                        $exePath = $matches[1]
                        $args = $matches[2]
                    } else {
                        $exePath = $uninstallString
                        $args = ''
                    }
                    
                    if (Test-Path $exePath) {
                        try {
                            Write-Host "Running uninstaller: $exePath" -ForegroundColor Cyan
                            if ($args) {
                                Start-Process -FilePath $exePath -ArgumentList "$args /SILENT" -Wait
                            } else {
                                Start-Process -FilePath $exePath -ArgumentList '/SILENT' -Wait
                            }
                            Write-Host 'Uninstaller completed' -ForegroundColor Green
                        } catch {
                            Write-Host "Failed to run uninstaller: $($_.Exception.Message)" -ForegroundColor Red
                        }
                    }
                }
            } catch {
                # Continue to next registry key if there's an error
                continue
            }
        }
    }
}

if ($mcafeeFound) {
    # Additional cleanup for McAfee services
    Write-Host 'Cleaning up McAfee services...' -ForegroundColor Cyan
    $mcafeeServices = Get-Service | Where-Object { $_.Name -like '*McAfee*' -or $_.DisplayName -like '*McAfee*' }
    foreach ($service in $mcafeeServices) {
        try {
            Stop-Service -Name $service.Name -Force -ErrorAction SilentlyContinue
            Set-Service -Name $service.Name -StartupType Disabled -ErrorAction SilentlyContinue
            Write-Host "Disabled service: $($service.DisplayName)" -ForegroundColor Green
        } catch {
            Write-Host "Failed to disable service $($service.DisplayName)" -ForegroundColor Red
        }
    }

    # Remove McAfee registry entries
    Write-Host 'Cleaning up McAfee registry entries...' -ForegroundColor Cyan
    $registryPaths = @(
        'HKLM:\SOFTWARE\McAfee',
        'HKLM:\SOFTWARE\Wow6432Node\McAfee',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\McAfee*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\McAfee*'
    )

    foreach ($path in $registryPaths) {
        if (Test-Path $path) {
            try {
                Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "Removed registry entries: $path" -ForegroundColor Green
            } catch {
                Write-Host "Failed to remove registry entries: $path" -ForegroundColor Red
            }
        }
    }
    
    Write-Host 'McAfee removal process completed. A system restart may be required.' -ForegroundColor Green
} else {
    Write-Host 'No McAfee products were detected on the system.' -ForegroundColor Green
}

# Check for Norton and Norton 360 and remove them
Write-Host 'Checking for Norton products...' -ForegroundColor Cyan

# Method 1: Check using WMI
$nortonProducts = $installedProducts | Where-Object { $_.Name -like '*Norton*' }

# Method 2: Check Program Files directories
$nortonPaths = @(
    "$programFiles\Norton",
    "$programFilesX86\Norton",
    "$programFiles\NortonInstaller",
    "$programFilesX86\NortonInstaller",
    "$programFiles\Norton 360",
    "$programFilesX86\Norton 360",
    "$programFiles\Common Files\Symantec Shared",
    "$programFilesX86\Common Files\Symantec Shared"
)

$nortonFound = $false

# Check WMI results
if ($nortonProducts) {
    $nortonFound = $true
    Write-Host 'Norton products found via WMI. Attempting removal...' -ForegroundColor Yellow
    foreach ($product in $nortonProducts) {
        try {
            Write-Host "Removing $($product.Name)..." -ForegroundColor Cyan
            $product.Uninstall()
            Write-Host "Successfully removed $($product.Name)" -ForegroundColor Green
        } catch {
            Write-Host "Failed to remove $($product.Name): $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

# Check Program Files
foreach ($path in $nortonPaths) {
    if (Test-Path $path) {
        $nortonFound = $true
        Write-Host "Found Norton installation at: $path" -ForegroundColor Yellow
        
        # Look for uninstaller executables
        $uninstallers = Get-ChildItem -Path $path -Recurse -Include @('Uninstall.exe', 'InstallWizard.exe', 'Remove.exe', 'SymSetup.exe') -ErrorAction SilentlyContinue
        foreach ($uninstaller in $uninstallers) {
            try {
                Write-Host "Running uninstaller: $($uninstaller.FullName)" -ForegroundColor Cyan
                Start-Process -FilePath $uninstaller.FullName -ArgumentList '/SILENT' -Wait
                Write-Host 'Uninstaller completed' -ForegroundColor Green
            } catch {
                Write-Host "Failed to run uninstaller: $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }
}

# Check registry uninstall keys
foreach ($key in $uninstallKeys) {
    if (Test-Path $key) {
        Get-ChildItem $key | ForEach-Object {
            $uninstallString = $null
            try {
                $uninstallString = (Get-ItemProperty -Path $_.PSPath).UninstallString
                $displayName = (Get-ItemProperty -Path $_.PSPath).DisplayName
                
                if (($displayName -like '*Norton*' -or $displayName -like '*Symantec*') -and $uninstallString) {
                    $nortonFound = $true
                    Write-Host "Found Norton product in registry: $displayName" -ForegroundColor Yellow
                    
                    # Extract the executable path and any arguments
                    if ($uninstallString -match '^"([^"]+)"(.*)') {
                        $exePath = $matches[1]
                        $args = $matches[2]
                    } else {
                        $exePath = $uninstallString
                        $args = ''
                    }
                    
                    if (Test-Path $exePath) {
                        try {
                            Write-Host "Running uninstaller: $exePath" -ForegroundColor Cyan
                            if ($args) {
                                Start-Process -FilePath $exePath -ArgumentList "$args /SILENT" -Wait
                            } else {
                                Start-Process -FilePath $exePath -ArgumentList '/SILENT' -Wait
                            }
                            Write-Host 'Uninstaller completed' -ForegroundColor Green
                        } catch {
                            Write-Host "Failed to run uninstaller: $($_.Exception.Message)" -ForegroundColor Red
                        }
                    }
                }
            } catch {
                # Continue to next registry key if there's an error
                continue
            }
        }
    }
}

if ($nortonFound) {
    # Additional cleanup for Norton services
    Write-Host 'Cleaning up Norton services...' -ForegroundColor Cyan
    $nortonServices = Get-Service | Where-Object { $_.Name -like '*Norton*' -or $_.DisplayName -like '*Norton*' -or $_.Name -like '*Symantec*' -or $_.DisplayName -like '*Symantec*' }
    foreach ($service in $nortonServices) {
        try {
            Stop-Service -Name $service.Name -Force -ErrorAction SilentlyContinue
            Set-Service -Name $service.Name -StartupType Disabled -ErrorAction SilentlyContinue
            Write-Host "Disabled service: $($service.DisplayName)" -ForegroundColor Green
        } catch {
            Write-Host "Failed to disable service $($service.DisplayName)" -ForegroundColor Red
        }
    }

    # Remove Norton registry entries
    Write-Host 'Cleaning up Norton registry entries...' -ForegroundColor Cyan
    $registryPaths = @(
        'HKLM:\SOFTWARE\Norton',
        'HKLM:\SOFTWARE\Wow6432Node\Norton',
        'HKLM:\SOFTWARE\Symantec',
        'HKLM:\SOFTWARE\Wow6432Node\Symantec',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Norton*',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Symantec*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Norton*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Symantec*'
    )

    foreach ($path in $registryPaths) {
        if (Test-Path $path) {
            try {
                Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "Removed registry entries: $path" -ForegroundColor Green
            } catch {
                Write-Host "Failed to remove registry entries: $path" -ForegroundColor Red
            }
        }
    }
    
    Write-Host 'Norton removal process completed. A system restart may be required.' -ForegroundColor Green
} else {
    Write-Host 'No Norton products were detected on the system.' -ForegroundColor Green
}

# Check for Microsoft 365/OneNote
Write-Host 'Checking for Microsoft 365/Office/OneNote...' -ForegroundColor Cyan

# Check Program Files location
$officePath = "C:\Program Files\Microsoft Office"
# Legacy Office setup uses an external XML file that can require user input.
# In a full run use registered quiet uninstallers and silent WinGet instead.
if (!$Unattended -and (Test-Path $officePath)) {
    Write-Host "Found Microsoft Office installation in Program Files. Attempting to remove..." -ForegroundColor Yellow
    
    $setupSucceeded = $false
    # Try using Office Setup for both Office and OneNote
    $setupPath = Join-Path $officePath "Office16\setup.exe"
    if (Test-Path $setupPath) {
        try {
            Write-Host "Running Office setup.exe uninstaller for Office..." -ForegroundColor Cyan
            $office = Start-Process -PassThru -FilePath $setupPath -ArgumentList "/uninstall ProPlus /config C:\Windows\Temp\uninstall.xml" -Wait -NoNewWindow
            Write-Host "Successfully initiated Office uninstallation" -ForegroundColor Green
            
            Write-Host "Running Office setup.exe uninstaller for OneNote..." -ForegroundColor Cyan
            $note = Start-Process -PassThru -FilePath $setupPath -ArgumentList "/uninstall OneNote /config C:\Windows\Temp\uninstall.xml" -Wait -NoNewWindow
            $setupSucceeded = $office.ExitCode -eq 0 -and $note.ExitCode -eq 0
            $removed++
        } catch {
            Write-Host "Failed to run Office/OneNote uninstaller: $($_.Exception.Message)" -ForegroundColor Red
            $skipped++
        }
    }

    # Only fall back to the deployment tool if setup did not run successfully.
    $odtPath = Join-Path $officePath "deployment\setup.exe"
    if (!$setupSucceeded -and (Test-Path $odtPath)) {
        try {
            Write-Host "Running Office Deployment Tool uninstaller..." -ForegroundColor Cyan
            Start-Process -FilePath $odtPath -ArgumentList "/configure", "C:\Windows\Temp\uninstall.xml" -Wait -NoNewWindow
            Write-Host "Successfully initiated ODT uninstallation" -ForegroundColor Green
            $removed++
        } catch {
            Write-Host "Failed to run ODT: $($_.Exception.Message)" -ForegroundColor Red
            $skipped++
        }
    }
}

# Store editions are handled once in the Appx pass below.

# Try registry uninstall strings
Write-Host "Checking registry for Office/OneNote uninstall strings..." -ForegroundColor Cyan
$officeCommands = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

foreach ($key in $uninstallKeys) {
    if (Test-Path $key) {
        Get-ChildItem $key | ForEach-Object {
            try {
                $displayName = (Get-ItemProperty -Path $_.PSPath).DisplayName
                if ($displayName -like "*Microsoft 365*" -or $displayName -like "*Office*" -or $displayName -like "*OneNote*") {
                    $entry = Get-ItemProperty -Path $_.PSPath
                    $uninstallString = if ($Unattended) { $entry.QuietUninstallString } else { $entry.UninstallString }
                    if ($uninstallString -and $officeCommands.Add($uninstallString)) {
                        Write-Host "Found product in registry: $displayName" -ForegroundColor Yellow
                        
                        if ($uninstallString -match '^"([^"]+)"(.*)') {
                            $exePath = $matches[1]
                            $args = $matches[2]
                        } else {
                            $exePath = $uninstallString
                            $args = ""
                        }
                        
                        if (Test-Path $exePath) {
                            try {
                                Write-Host "Running uninstaller: $exePath" -ForegroundColor Cyan
                                Start-Process -FilePath $exePath -ArgumentList $args -Wait -NoNewWindow
                                Write-Host "Successfully ran uninstaller" -ForegroundColor Green
                                $removed++
                            } catch {
                                Write-Host "Failed to run uninstaller: $($_.Exception.Message)" -ForegroundColor Red
                                $skipped++
                            }
                        }
                    }
                }
            } catch {
                continue
            }
        }
    }
}

# Also try to remove via winget as a last resort
Write-Host "Checking for Microsoft 365/OneNote via winget..." -ForegroundColor Cyan

# Check for Office
$wingetCheck = winget list --id "Microsoft.Office" --exact --accept-source-agreements --disable-interactivity 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "Found Microsoft 365 via winget. Attempting to remove..." -ForegroundColor Yellow
    winget uninstall --id "Microsoft.Office" --silent --accept-source-agreements --disable-interactivity 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Host "Successfully removed Microsoft 365 via winget" -ForegroundColor Green
        $removed++
    } else {
        Write-Host "Failed to remove Microsoft 365 via winget" -ForegroundColor Red
        $skipped++
    }
}

# Check for OneNote
$wingetCheck = winget list --id "Microsoft.Office.OneNote" --exact --accept-source-agreements --disable-interactivity 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "Found OneNote via winget. Attempting to remove..." -ForegroundColor Yellow
    winget uninstall --id "Microsoft.Office.OneNote" --silent --accept-source-agreements --disable-interactivity 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Host "Successfully removed OneNote via winget" -ForegroundColor Green
        $removed++
    } else {
        Write-Host "Failed to remove OneNote via winget" -ForegroundColor Red
        $skipped++
    }
}

if ($Unattended) {
    $remainingOffice = Get-ItemProperty -Path ($uninstallKeys | ForEach-Object { "$_\*" }) -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match '^Microsoft (365|Office|OneNote)\b' }
}

# The AI step normally applies these policies first. Standalone cleanup still covers them.
$advanced = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$copilot = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'
if ((Get-ItemPropertyValue -LiteralPath $advanced -Name ShowCopilotButton -ErrorAction SilentlyContinue) -ne 0) {
    if (!(Test-Path -LiteralPath $advanced)) { New-Item -Path $advanced -Force | Out-Null }
    Set-ItemProperty -LiteralPath $advanced -Name ShowCopilotButton -Value 0 -Type DWord -Force
}
if ((Get-ItemPropertyValue -LiteralPath $copilot -Name TurnOffWindowsCopilot -ErrorAction SilentlyContinue) -ne 1) {
    if (!(Test-Path -LiteralPath $copilot)) { New-Item -Path $copilot -Force | Out-Null }
    Set-ItemProperty -LiteralPath $copilot -Name TurnOffWindowsCopilot -Value 1 -Type DWord -Force
}

# Get all installed UWP apps for all users
$keep = @('__APP_NAMES_PLACEHOLDER__')
$essentialPatterns = @('__ESSENTIAL_PREFIXES__')
function Test-ProtectedApp([string]$Name) {
    if ($Name -in $keep) { return $true }
    foreach ($pattern in $essentialPatterns) {
        if ($Name -like $pattern) { return $true }
    }
    return $false
}
$apps = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue |
    Where-Object { !(Test-ProtectedApp $_.Name) } |
    Sort-Object -Property PackageFullName -Unique

$total = @($apps).Count
$current = 0
$removed = 0
$skipped = 0
$essential = 0

foreach ($app in $apps) {
    $current++
    $percentComplete = [math]::Round(($current / $total) * 100)
    Write-Host "[$percentComplete%] Processing $($app.Name)..." -ForegroundColor Cyan -NoNewline

    try {
        Remove-AppxPackage -Package $app.PackageFullName -AllUsers -ErrorAction Stop | Out-Null
        Write-Host " Removed" -ForegroundColor Green
        $removed++
    } catch {
        # Check if this is a system app
        if ($app.NonRemovable -or $app.Name.StartsWith('Windows') -or $app.Name.StartsWith('Microsoft.Windows') -or $app.Name.StartsWith('Microsoft.UI') -or $app.Name.StartsWith('Microsoft.NET')) {
            Write-Host " Skipped - System Required" -ForegroundColor Green
            $essential++
        } else {
            Write-Host " Skipped - Protected Component" -ForegroundColor Yellow
            $skipped++
        }
    }
}

Write-Host "`nBloatware removal completed!" -ForegroundColor Green
Write-Host "Total apps processed: $total" -ForegroundColor Cyan
Write-Host "Successfully removed: $removed" -ForegroundColor Green
Write-Host "System required: $essential" -ForegroundColor Green
if ($skipped -gt 0) {
    Write-Host "Protected components: $skipped" -ForegroundColor Yellow
}

if ($Unattended -and $remainingOffice) { exit 2 }
