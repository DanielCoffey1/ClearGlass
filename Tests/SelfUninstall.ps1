# Run with PowerShell 7 after building. Only the decision and path validation are invoked.
param([string]$AssemblyPath = "$PSScriptRoot\..\bin\Debug\net6.0-windows\ClearGlass.dll")
$ErrorActionPreference = 'Stop'
$dll = [Reflection.Assembly]::LoadFrom((Resolve-Path $AssemblyPath).Path)
$type = $dll.GetType('ClearGlass.Services.SelfUninstallService', $true)
$flags = [Reflection.BindingFlags]'Static, NonPublic'
$decide = $type.GetMethod('ShouldUninstall', $flags)
$cases = 0
foreach ($requested in $false, $true) {
    foreach ($expected in 8, 9) {
        foreach ($done in 0..($expected + 1)) {
            foreach ($failed in 0..$done) {
                $actual = $decide.Invoke($null, @($requested, $done, $expected, $failed))
                if ($actual -ne ($requested -and $done -eq $expected -and $failed -eq 0)) {
                    throw "Unexpected result for requested=$requested completed=$done expected=$expected failures=$failed"
                }
                $cases++
            }
        }
    }
}
"$cases completion cases passed"

$validate = $type.GetMethod('ValidatePath', $flags)
$folder = Join-Path ([IO.Path]::GetTempPath()) ("ClearGlass-test-" + [guid]::NewGuid())
$app = Join-Path $folder ClearGlass.exe
$valid = Join-Path $folder unins000.exe
$data = Join-Path $folder unins000.dat
New-Item -ItemType Directory -Path $folder | Out-Null
try {
    New-Item -ItemType File -Path $valid | Out-Null
    if ($validate.Invoke($null, [string[]]@($valid, $app, $folder))) { throw 'Missing data file accepted' }
    New-Item -ItemType File -Path $data | Out-Null
    if ($validate.Invoke($null, [string[]]@($valid, $app, $folder)) -ne $valid) { throw 'Valid installer path rejected' }
    foreach ($candidate in $null, 'unins000.exe', "$folder\other\unins000.exe", $app, "$valid /foo") {
        if ($validate.Invoke($null, [string[]]@($candidate, $app, $folder))) { throw 'Invalid uninstaller path accepted' }
    }
    if ($validate.Invoke($null, [string[]]@($valid, 'dotnet.exe', $folder))) { throw 'Development host accepted' }
    'Uninstaller path checks passed'
} finally {
    Remove-Item -LiteralPath $valid, $data -ErrorAction SilentlyContinue
    [IO.Directory]::Delete($folder)
}
