# Exercise only the preference helpers and result reporting using in-memory substitutes.
$ErrorActionPreference = 'Stop'
$source = Get-Content "$PSScriptRoot\..\Scripts\OptimizeWindows.ps1" -Raw
$errors = $null
$tree = [System.Management.Automation.Language.Parser]::ParseInput($source, [ref]$null, [ref]$errors)
if ($errors) { throw "$errors" }
$helpers = $tree.FindAll({
    param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        $node.Name -in 'Invoke-Change','Set-Preferences'
}, $true)
$widgets = $tree.Find({
    param($node)
    $node -is [System.Management.Automation.Language.CommandAst] -and
        $node.GetCommandName() -eq 'Set-Preferences' -and $node.Extent.Text.Contains('AllowNewsAndInterests')
}, $true)
if (!$widgets -or $helpers.Count -ne 2) { throw 'Missing preference code' }
$report = $tree.EndBlock.Statements[-1].Extent.Text
if (!$report.StartsWith('if ($failures.Count -or $minorWarnings.Count)')) { throw 'Review result reporting' }

function Test-Outcome($mode, $expected) {
    $Preview = $false
    $failures = [System.Collections.Generic.List[string]]::new()
    $minorWarnings = [System.Collections.Generic.List[string]]::new()
    $messages = [System.Collections.Generic.List[string]]::new()
    function Test-Path { $true }
    function New-Item {}
    function Add-Content { process { $messages.Add([string]$_) } }
    function Set-ItemProperty {
        if ($mode -eq 'unexpected') { throw 'Unexpected error' }
        if ($mode -ne 'success') { throw [UnauthorizedAccessException]::new('Access denied') }
    }
    foreach ($helper in $helpers) { . ([scriptblock]::Create($helper.Extent.Text)) }
    & ([scriptblock]::Create($widgets.Extent.Text))
    if ($mode -eq 'mixed') { Set-Preferences 'Mock' @{ Required = 1 } }
    $actual = & ([scriptblock]::Create(($report -replace 'exit ', 'return ') + [Environment]::NewLine + 'return 0'))
    if ($actual -ne $expected -or ($mode -ne 'success' -and !($messages -match 'AllowNewsAndInterests'))) {
        throw "$mode expected $expected got $actual. $messages"
    }
}
Test-Outcome success 0
Test-Outcome denied 3
Test-Outcome unexpected 2
Test-Outcome mixed 2
'Optimization warning tests passed.'
