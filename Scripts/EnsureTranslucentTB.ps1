# The Store package supplies the native per-user startup task.
$ErrorActionPreference = 'Stop'
function Get-TranslucentTB {
    Get-AppxPackage -Name '28017CharlesMilette.TranslucentTB' |
        Where-Object { $_.PackageFamilyName -eq '28017CharlesMilette.TranslucentTB_v826wp6bftszj' -and $_.Status -eq 'Ok' } |
        Select-Object -First 1
}

$package = Get-TranslucentTB
if (!$package) {
    $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
    if (!$winget) { exit 2 }
    $install = Start-Process -FilePath $winget.Source -NoNewWindow -PassThru -ArgumentList @(
        'install', '--id', '9PF4KZ2VN4W9', '--exact', '--source', 'msstore',
        '--silent', '--disable-interactivity', '--accept-source-agreements', '--accept-package-agreements'
    )
    if (!$install.WaitForExit(180000)) { exit 3 }
    for ($attempt = 0; $attempt -lt 10; $attempt++) {
        $package = Get-TranslucentTB
        if ($package) { break }
        Start-Sleep -Milliseconds 500
    }
    if (!$package) { exit 4 }
}

$manifest = Get-AppxPackageManifest -Package $package.PackageFullName
$app = $manifest.SelectSingleNode("//*[local-name()='Application' and @Id='TranslucentTB']")
if (!$app) { exit 5 }
if (!$app.SelectSingleNode(".//*[local-name()='StartupTask' and @TaskId='TranslucentTB' and @Enabled='true']")) {
    exit 6
}
