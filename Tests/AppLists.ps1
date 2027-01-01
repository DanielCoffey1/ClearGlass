# Run with PowerShell 7 after building. No window, package manager or system cleanup is started.
param([string]$AssemblyPath = "$PSScriptRoot\..\bin\Debug\net6.0-windows\ClearGlass.dll")
$ErrorActionPreference = 'Stop'
$dll = [Reflection.Assembly]::LoadFrom((Resolve-Path $AssemblyPath).Path)
$flags = [Reflection.BindingFlags]'Static, NonPublic'
$parse = $dll.GetType('ClearGlass.Services.WingetService', $true).GetMethod('ParseApps', $flags)
$filter = $dll.GetType('ClearGlass.MainWindow', $true).GetMethod('FilterApps', $flags)

$sample = @"
Loading...
Name               Id                         Version     Source
-----------------------------------------------------------------
Windows Terminal   Microsoft.WindowsTerminal  1.21.0      winget

Incomplete         Missing.Version
Steam Example      Steam App 123              2.1
"@
$apps = [ClearGlass.Models.InstalledApp[]]@($parse.Invoke($null, @($sample)) | ForEach-Object { $_ })
if ($apps.Count -ne 2 -or $apps[0].Name -ne 'Windows Terminal' -or
    $apps[0].Version -ne '1.21.0' -or $apps[1].Id -ne 'Steam App 123') {
    throw 'Unexpected WinGet row parsing'
}
if ($parse.Invoke($null, @("No header  No.Id  0")) | ForEach-Object { $_ }) {
    throw 'Accepted an unrecognized package list'
}

function Test-Selection($rows, $visible, $label) {
    $method = $filter.MakeGenericMethod($rows[0].GetType())
    $rows[0].IsSelected = $true
    $method.Invoke($null, @('sTEAM', $rows, $visible, $label))
    if ($visible.Count -ne 1 -or $visible[0] -ne $rows[1]) { throw 'Search missed the expected app' }
    $visible[0].IsSelected = $true
    $method.Invoke($null, @('  ', $rows, $visible, $label))
    if ($visible.Count -ne 2 -or !$visible[0].IsSelected -or !$visible[1].IsSelected -or
        $visible[0] -ne $rows[0] -or $visible[1] -ne $rows[1]) {
        throw 'Filtering lost a selection or changed the list order'
    }
}

Test-Selection $apps ([Collections.ObjectModel.ObservableCollection[ClearGlass.Models.InstalledApp]]::new()) `
    ([Func[ClearGlass.Models.InstalledApp,string]]{ param($app) $app.Name })

$keep = [ClearGlass.Models.WindowsApp[]]@(
    @{ Name = 'First.Package'; DisplayName = 'Windows Terminal' }
    @{ Name = 'Second.Package'; DisplayName = 'Steam Example' }
)
Test-Selection $keep ([Collections.ObjectModel.ObservableCollection[ClearGlass.Models.WindowsApp]]::new()) `
    ([Func[ClearGlass.Models.WindowsApp,string]]{ param($app) $app.DisplayName })
'Package parsing and both selection filters passed.'
