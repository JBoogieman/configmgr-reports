<#
    Prints a report query ready for SSMS: its DECLARE test line, then the SQL with shared parts filled in.
    Example: .\Reports\Show-Query.ps1 .\Reports\Queries\WindowsReleases\Devices.sql -Copy
#>
param(
    [Parameter(Mandatory)][string]$Path,
    [switch]$Copy
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Reports.Common.ps1')
$full = (Resolve-Path -LiteralPath $Path).ProviderPath
$header = [regex]::Match([System.IO.File]::ReadAllText($full), '^\s*/\*[\s\S]*?\*/').Value
$declare = [regex]::Match($header, '(?m)^SSMS:\s*(DECLARE .*)$').Groups[1].Value
$text = $(if ($declare) { $declare + "`r`n" } else { '' }) + (Read-RptQuery $full)
if ($Copy) { Set-Clipboard -Value $text }
$text
