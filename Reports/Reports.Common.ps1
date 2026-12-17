<#
    Shared helpers for the other scripts (dot-sourced). Read-only: defines functions and reads brand.psd1.
#>
function Get-RptVersion {
    param([string]$RepoRoot)
    $txt = Join-Path $RepoRoot 'Reports\version.txt'
    if (Test-Path -LiteralPath $txt) { return ([System.IO.File]::ReadAllText($txt)).Trim() }
    $path = Join-Path $RepoRoot 'SharedAssemblyInfo.cs'
    $m = [regex]::Match([System.IO.File]::ReadAllText($path), 'AssemblyInformationalVersion\("([^"]+)"\)')
    if (-not $m.Success) { throw "No AssemblyInformationalVersion in $path" }
    $m.Groups[1].Value
}

function Read-RptQuery {
    param([string]$Path)
    $text = [System.IO.File]::ReadAllText($Path) -replace "`r?`n", "`r`n"
    $text = $text -replace '^\s*/\*[\s\S]*?\*/\s*', ''
    $shared = Join-Path (Split-Path (Split-Path $Path -Parent) -Parent) '_Shared'
    if ((Split-Path (Split-Path $Path -Parent) -Leaf) -eq '_Shared') { $shared = Split-Path $Path -Parent }
    $text = [regex]::Replace($text, '(?m)^[ \t]*--#include[ \t]+(\w+)[ \t]*\r?$', {
        param($m)
        $inc = Join-Path $shared ($m.Groups[1].Value + '.cte.sql')
        if (-not (Test-Path -LiteralPath $inc)) { throw "$Path includes $($m.Groups[1].Value), but there's no $inc" }
        Read-RptQuery $inc
    })
    $text.TrimEnd()
}

function Get-RptSite {
    param([Parameter(Mandatory)][string]$SiteServer)
    $loc = @(Get-WmiObject -ComputerName $SiteServer -Namespace 'root\SMS' -Class SMS_ProviderLocation -ErrorAction Stop |
        Where-Object { $_.ProviderForLocalSite }) | Select-Object -First 1
    if (-not $loc) { throw "No SMS Provider for a local site on $SiteServer." }
    [pscustomobject]@{ SiteCode = $loc.SiteCode; Provider = $loc.Machine; Namespace = "root\SMS\site_$($loc.SiteCode)" }
}

function Get-RptReportingPoint {
    param([Parameter(Mandatory)]$Site)
    $roles = @(Get-WmiObject -ComputerName $Site.Provider -Namespace $Site.Namespace -Class SMS_SCI_SysResUse `
        -Filter "RoleName = 'SMS SRS Reporting Point' AND SiteCode = '$($Site.SiteCode)'" -ErrorAction Stop)
    foreach ($r in $roles) {
        $props = @{}
        foreach ($p in $r.Props) { $props[$p.PropertyName] = if ($p.Value2) { $p.Value2 } else { $p.Value1 } }
        [pscustomobject]@{
            Server          = ($r.NetworkOSPath -replace '^\\\\', '')
            ReportServerUri = ([string]$props['ReportServerUri']).TrimEnd('/')
            RootFolder      = [string]$props['RootFolder']
            PortalUri       = ([string]$props['ReportManagerUri']).TrimEnd('/')
        }
    }
}

function New-RptSsrsProxy {
    param([Parameter(Mandatory)][string]$ReportServerUri)
    $proxy = New-WebServiceProxy -Uri "$ReportServerUri/ReportService2010.asmx?wsdl" -UseDefaultCredential -ErrorAction Stop
    $proxy.Url = "$ReportServerUri/ReportService2010.asmx"
    $proxy.UseDefaultCredentials = $true
    $proxy.Credentials = [System.Net.CredentialCache]::DefaultNetworkCredentials
    $proxy.Timeout = 300000
    $proxy
}

function Get-RptBrand {
    param([string]$Path = (Join-Path $PSScriptRoot 'brand.psd1'))
    $b = Import-PowerShellDataFile -LiteralPath $Path
    foreach ($k in 'Name', 'PackName', 'FooterNote', 'FolderName', 'FolderDescription', 'AccentColor', 'LogName', 'AppName') {
        if (-not $b.ContainsKey($k)) { throw "$Path has no $k." }
    }
    if ($b.AccentColor -notmatch '^#[0-9A-Fa-f]{6}$') { throw "$Path`: AccentColor must look like #1F4E79." }
    if ($b.ContainsKey('Theme')) {
        foreach ($k in @($b.Theme.Keys)) { if ($b.Theme[$k] -notmatch '^#[0-9A-Fa-f]{6}$') { throw "$Path`: Theme.$k must look like #1F4E79." } }
    }
    if ($b.FolderName -match '[/\\?;@&=+$,:*"<>|]' -or -not $b.FolderName.Trim()) { throw "$Path`: FolderName '$($b.FolderName)' isn't a valid report folder name." }
    $b
}

function Get-RptReportFolder {
    param([Parameter(Mandatory)][string]$RootFolder, [string]$FolderName = $ReportsBrand.FolderName)
    "/$RootFolder/$FolderName"
}

$RptDataSourceGuid = '{5C6358F2-4BB6-4a1b-A16E-8D96795D8602}'
$ReportsBrand = Get-RptBrand
