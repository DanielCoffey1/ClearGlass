# Run only the UAC block against a disposable current-user registry key.
$ErrorActionPreference = 'Stop'
$source = Get-Content "$PSScriptRoot\..\Scripts\OptimizeWindows.ps1" -Raw
$ast = [scriptblock]::Create($source).Ast
$helpers = $ast.FindAll({param($n)
    $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
    $n.Name -in 'Invoke-Change','Set-Preferences'
}, $true)
foreach ($helper in $helpers) { . ([scriptblock]::Create($helper.Extent.Text)) }
$block = $ast.Find({param($n)
    $n -is [System.Management.Automation.Language.IfStatementAst] -and
    $n.Clauses[0].Item1.Extent.Text -eq '$NeverNotify'
}, $true)
$target = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
$key = "HKCU:\Software\ClearGlassTest-$([guid]::NewGuid())"
$code = $block.Extent.Text.Replace($target, $key)
if (!$code.Contains($key) -or $code -match 'HKLM|HKEY_LOCAL_MACHINE') { throw 'Unsafe test target' }
$action = [scriptblock]::Create($code)
$failures = [Collections.Generic.List[string]]::new()
$Preview = $false
$names = 'ConsentPromptBehaviorAdmin','PromptOnSecureDesktop','EnableLUA'
New-Item -Path $key -ErrorAction Stop | Out-Null
try {
    foreach ($name in $names) { New-ItemProperty -Path $key -Name $name -PropertyType DWord -Value 1 | Out-Null }
    foreach ($NeverNotify in $false,$true,$true) {
        & $action
        $item = Get-Item -LiteralPath $key
        foreach ($name in $names) {
            $expected = [int](!$NeverNotify -or $name -eq 'EnableLUA')
            if ($item.GetValueKind($name) -ne 'DWord' -or $item.GetValue($name) -ne $expected) { throw $name }
        }
        if ($failures.Count -or $item.ValueCount -ne 3) { throw 'Unexpected registry changes' }
    }
} finally {
    Remove-Item -LiteralPath $key -ErrorAction Stop
}
'Isolated registry tests passed.'
