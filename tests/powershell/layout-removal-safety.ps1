# Tests the source without touching System32 or the real registry.
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '../..'
$source = Join-Path $root 'All Keyboard Layouts (1.0.3.40)/MagicKeyboard.ps1'
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($source, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw ($parseErrors -join [Environment]::NewLine) }

foreach ($name in @('Invoke-UninstallAction', 'Invoke-ReinstallAction')) {
    $def = $ast.Find({
        param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name
    }, $true)
    if (-not $def) { throw "Missing $name" }
    . ([scriptblock]::Create($def.Extent.Text))
}

$script:RunningOnWindows = $true
$script:System32 = [IO.Path]::GetTempPath()
$script:inspection = @()
$script:messages = @()
$script:denyRead = $false
function Get-LayoutMatrix {
    [pscustomobject]@{
        FixtureA = [pscustomobject]@{ reg_key = 'a0000809'; file = 'FixtureA.dll' }
        FixtureB = [pscustomobject]@{ reg_key = 'a0000813'; file = 'FixtureB.dll' }
    }
}
function Write-Header { param($Text) }
function Write-Status { param($Message, $Type) $script:messages += $Message }
function Test-Path {
    [CmdletBinding()]
    param([string]$LiteralPath)
    $script:inspection += $LiteralPath
    if ($script:denyRead) { throw 'Fixture policy denied access' }
    return $LiteralPath -match 'a0000809$|FixtureA\.dll$'
}
function Remove-Item { throw 'Fixture must never delete anything' }
function Invoke-Elevate { throw 'Fixture must not elevate' }
function Invoke-InstallAction { throw 'Fixture must not install anything' }
function Assert { param([bool]$Condition, [string]$Message) if (-not $Condition) { throw $Message } }

Assert ((Invoke-UninstallAction) -eq 2) 'Expected blocked Uninstall'
Assert ((Invoke-ReinstallAction) -eq 2) 'Expected blocked Reinstall'
Assert ($inspection.Count -eq 0) 'A blocked action should not inspect or mutate Windows'
Assert ((Invoke-UninstallAction -DryRunMode) -eq 0) 'Expected readable inventory'
Assert ($inspection.Count -eq 4) 'Expected both entries and both files checked'
Assert (($messages -join ' ') -match 'Found 1 registry entries and 1 files') 'Expected actual presence counts'
$script:inspection = @()
Assert ((Invoke-ReinstallAction -DryRunMode -LayoutFilter FixtureB) -eq 0) 'Expected filtered read-only inventory'
Assert ($inspection.Count -eq 2) 'Expected one registry entry and file checked'
Assert (($messages[-1]) -match 'Found 0 registry entries and 0 files') 'Expected absent items not counted'
$script:inspection = @()
Assert ((Invoke-UninstallAction -DryRunMode -LayoutFilter Unknown) -eq 1) 'Expected unknown filter to fail'
Assert ($inspection.Count -eq 0) 'Unknown filter must not visit any layout'
$script:denyRead = $true
Assert ((Invoke-UninstallAction -DryRunMode) -eq 1) 'Expected denied inspection to fail'
Assert (($messages[-1]) -match 'inventory incomplete') 'Expected an incomplete inventory, not success'
Write-Host 'PASS: blocked writes, read-only inventory, filters and denied inspection.'
