# Ensure the current user has Game Bar without opening a Store window.
$ErrorActionPreference = 'Stop'
function Test-GameBar {
    return [bool](Get-AppxPackage -Name Microsoft.XboxGamingOverlay |
        Where-Object { $_.Status -eq 'Ok' })
}

if (Test-GameBar) { exit 0 }
$winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
if (!$winget) { exit 2 }

$install = Start-Process -FilePath $winget.Source -NoNewWindow -PassThru -ArgumentList @(
    'install', '--id', '9NZKPSTSNW4P', '--exact', '--source', 'msstore',
    '--silent', '--disable-interactivity', '--accept-source-agreements', '--accept-package-agreements'
)
if (!$install.WaitForExit(180000)) { exit 3 }
# Verify the actual registration even when WinGet reports "already installed".
for ($attempt = 0; $attempt -lt 5; $attempt++) {
    if (Test-GameBar) { exit 0 }
    Start-Sleep -Seconds 1
}
exit 4
