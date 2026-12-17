<#
    Installs (or with -Uninstall removes) the reports on the site's reporting services point.
    Finds the site, the reporting point and the site's data source from -SiteServer (the SMS Provider), shows the plan
    and asks y/n before any change. Writes only to the report server folder ConfigMgr_<site>/<folder>; never to the
    site database, built-in reports or permissions. Windows PowerShell 5.1, nothing to install.
    Parameters: -SiteServer, -ReportServerUri (only with several reporting points), -FolderName, -Uninstall, -WhatIf, -Yes.
    Example: .\Reports\Deploy-Reports.ps1 -SiteServer siteserver.contoso.com -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$SiteServer,
    [string]$ReportServerUri,
    [string]$FolderName,
    [switch]$Uninstall,
    [switch]$Yes
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$root = $PSScriptRoot
. (Join-Path $root 'Reports.Common.ps1')

$brand = $ReportsBrand
if (-not $FolderName) { $FolderName = $brand.FolderName }
if ($FolderName -match '[/\\?;@&=+$,:*"<>|]' -or -not $FolderName.Trim()) { throw "'$FolderName' isn't a valid report folder name." }
$log = Join-Path ([System.IO.Path]::GetTempPath()) $brand.LogName
function Say([string]$Text, [string]$Color = 'Gray') {
    Write-Host $Text -ForegroundColor $Color
    Add-Content -WhatIf:$false -LiteralPath $log -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $Text)
}
function Confirm-Step([string]$Question) {
    if ($Yes) { return $true }
    (Read-Host "$Question y/n") -eq 'y'
}

if ($PSVersionTable.PSEdition -eq 'Core') { throw 'Run this in Windows PowerShell 5.1 (powershell.exe). PowerShell 7 has no New-WebServiceProxy.' }
if (-not $SiteServer) { $SiteServer = Read-Host 'Site server (the one with the SMS Provider)' }
if (-not $SiteServer) { throw 'No site server given.' }

Say "$($brand.PackName) deploy, $(Get-Date -Format g). Log: $log" 'Cyan'
$version = Get-RptVersion -RepoRoot (Split-Path $root -Parent)

$site = Get-RptSite -SiteServer $SiteServer
Say "Site $($site.SiteCode), SMS Provider on $($site.Provider)."
$points = @(Get-RptReportingPoint -Site $site)
if (-not $points) { throw "Site $($site.SiteCode) has no reporting services point. Add one first (Administration > Site Configuration > Servers and Site System Roles)." }
if ($ReportServerUri) {
    $point = $points | Where-Object { $_.ReportServerUri -eq $ReportServerUri.TrimEnd('/') } | Select-Object -First 1
    if (-not $point) { throw "No reporting point with $ReportServerUri. The site has: $(($points | ForEach-Object ReportServerUri) -join ', ')" }
} elseif ($points.Count -gt 1) {
    for ($i = 0; $i -lt $points.Count; $i++) { Say ("  {0}. {1} ({2})" -f ($i + 1), $points[$i].ReportServerUri, $points[$i].Server) }
    $pick = Read-Host 'Which reporting point? Number'
    $n = 0
    if (-not [int]::TryParse($pick, [ref]$n) -or $n -lt 1 -or $n -gt $points.Count) { throw "No reporting point number $pick. Nothing changed." }
    $point = $points[$n - 1]
} else { $point = $points[0] }
if (-not $point.ReportServerUri -or -not $point.RootFolder) { throw "The reporting point on $($point.Server) has no report server URL or folder in its settings." }
$folder = Get-RptReportFolder -RootFolder $point.RootFolder -FolderName $FolderName
$dataSourcePath = "/$($point.RootFolder)/$RptDataSourceGuid"
Say "Reporting point $($point.Server): $($point.ReportServerUri), folder /$($point.RootFolder)."

$rs = New-RptSsrsProxy -ReportServerUri $point.ReportServerUri
$rsNs = $rs.GetType().Namespace
if ($rs.GetItemType("/$($point.RootFolder)") -ne 'Folder') { throw "/$($point.RootFolder) isn't on $($point.ReportServerUri). Is the reporting point healthy? Check srsrp.log on $($point.Server)." }
if ($rs.GetItemType($dataSourcePath) -ne 'DataSource') { throw "The site's data source $dataSourcePath isn't there. Check the reporting point (srsrp.log)." }
$folderType = $rs.GetItemType($folder)

if ($Uninstall) {
    if ($folderType -eq 'Unknown') { Say "$folder isn't there. Nothing to remove." 'Green'; return }
    $ours = @(Get-ChildItem -LiteralPath (Join-Path $root 'Rdl') -Filter '*.rdl' | ForEach-Object { $_.BaseName })
    $children = @($rs.ListChildren($folder, $false))
    $mine = @($children | Where-Object { $_.TypeName -eq 'Report' -and $ours -contains $_.Name })
    $theirs = @($children | Where-Object { -not ($_.TypeName -eq 'Report' -and $ours -contains $_.Name) })
    if (-not $mine) { Say "None of the $($brand.PackName) are in $folder. Nothing to remove." 'Green'; return }
    Say "Will delete $($mine.Count) report(s):" 'Yellow'
    $mine | ForEach-Object { Say "  $($_.Path)" }
    if ($theirs) { Say "Leaving $($theirs.Count) other item(s) in $folder alone: $(($theirs | ForEach-Object Name) -join ', ')" }
    else { Say "Then the empty folder $folder." }
    if (-not $PSCmdlet.ShouldProcess($folder, "Delete $($mine.Count) report(s)")) { return }
    if (-not (Confirm-Step 'Delete them?')) { Say 'Nothing changed.'; return }
    foreach ($m in $mine) { $rs.DeleteItem($m.Path); Say "Deleted $($m.Path)." 'Green' }
    if (-not $theirs) { $rs.DeleteItem($folder); Say "Deleted $folder." 'Green' }
    return
}

$files = @(Get-ChildItem -LiteralPath (Join-Path $root 'Rdl') -Filter '*.rdl' | Sort-Object Name)
if (-not $files) { throw 'No .rdl files in Reports\Rdl.' }
Say "Plan ($($brand.PackName) $version):" 'Yellow'
if ($folderType -eq 'Unknown') { Say "  create folder $folder" }
elseif ($folderType -ne 'Folder') { throw "$folder exists but is a $folderType, not a folder. Rename or remove it first." }
else { Say "  folder $folder is there" }
if ($folderType -eq 'Folder') {
    $ourNames = @($files | ForEach-Object { $_.BaseName })
    $others = @($rs.ListChildren($folder, $false) | Where-Object { $ourNames -notcontains $_.Name })
    if ($others) { Say "  left alone: $(($others | ForEach-Object Name) -join ', ')" }
}
foreach ($f in $files) {
    $path = "$folder/$($f.BaseName)"
    $state = if ($folderType -eq 'Folder' -and $rs.GetItemType($path) -eq 'Report') { 'replace' } else { 'add' }
    Say "  $state report $path, data source $dataSourcePath"
}
if (-not $PSCmdlet.ShouldProcess($folder, "Upload $($files.Count) report(s)")) { return }
if (-not (Confirm-Step 'Go ahead?')) { Say 'Nothing changed.'; return }

if ($folderType -eq 'Unknown') {
    $desc = New-Object "$rsNs.Property"; $desc.Name = 'Description'; $desc.Value = $brand.FolderDescription
    $null = $rs.CreateFolder($FolderName, "/$($point.RootFolder)", @($desc))
    Say "Created $folder." 'Green'
}
$failed = 0
foreach ($f in $files) {
    $name = $f.BaseName
    $path = "$folder/$name"
    try {
        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        $desc = New-Object "$rsNs.Property"; $desc.Name = 'Description'
        $desc.Value = ([xml][System.IO.File]::ReadAllText($f.FullName)).Report.Description
        $warnings = $null
        $null = $rs.CreateCatalogItem('Report', $name, $folder, $true, $bytes, @($desc), [ref]$warnings)
        $sources = @($rs.GetItemDataSources($path))
        $fixed = foreach ($s in $sources) {
            $ref = New-Object "$rsNs.DataSourceReference"; $ref.Reference = $dataSourcePath
            $ds = New-Object "$rsNs.DataSource"; $ds.Name = $s.Name; $ds.Item = $ref
            $ds
        }
        if ($fixed) { $rs.SetItemDataSources($path, @($fixed)) }
        $shown = @(@($warnings) | Where-Object { $_ -and $_.Code -notin 'rsDataSourceReferenceNotPublished', 'rsOverlappingReportItems' })
        $note = if ($shown) { " ($($shown.Count) server warning(s): $(($shown | ForEach-Object Message) -join '; '))" } else { '' }
        Say "Uploaded $path$note" 'Green'
    } catch {
        $failed++
        Say "FAILED $($path): $($_.Exception.Message)" 'Red'
    }
}
if ($failed) { Say "$failed of $($files.Count) report(s) failed; the others are uploaded. Fix the cause and run this again." 'Red'; exit 1 }
Say "Done. Open them in the console under Monitoring > Reporting > Reports > $FolderName, or at $($point.ReportServerUri)?$folder" 'Green'
