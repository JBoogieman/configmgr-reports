<#
    Times every report query against the site database with your Windows sign-in. Writes only query names, row
    counts and timings to Reports\Tools\Results; no device names or other data. Read-only (single SELECTs).
    Parameters: -SqlServer, -Database (CM_<site>), -CollID (default SMS00001), -Repeat (default 3).
    Example: .\Reports\Tools\Test-QueryTimings.ps1 -SqlServer sql01 -Database CM_ABC
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SqlServer,
    [Parameter(Mandatory)][string]$Database,
    [string]$UserSIDs = 'disabled',
    [string]$CollID = 'SMS00001',
    [string]$Filter = 'All',
    [string]$DeviceName,
    [string]$Software = 'Microsoft',
    [string]$UserName = '',
    [string]$AssignmentID,
    [ValidateRange(1, 20)][int]$Repeat = 3
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$reports = Split-Path $PSScriptRoot -Parent
. (Join-Path $reports 'Reports.Common.ps1')

$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source'] = $SqlServer
$builder['Initial Catalog'] = $Database
$builder['Integrated Security'] = $true
$builder['Application Name'] = $ReportsBrand.AppName
$builder['ApplicationIntent'] = 'ReadOnly'
$conn = New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
$script:messages = New-Object System.Collections.Generic.List[string]
$conn.add_InfoMessage({ param($s, $e) $script:messages.Add($e.Message) })
$conn.Open()

function Invoke-Timed([string]$Sql) {
    $script:messages.Clear()
    $cmd = $conn.CreateCommand()
    $cmd.CommandTimeout = 600
    $cmd.CommandText = "SET STATISTICS IO ON; SET STATISTICS TIME ON;`r`n$Sql`r`n;SET STATISTICS IO OFF; SET STATISTICS TIME OFF;"
    $null = $cmd.Parameters.Add('@UserSIDs', [System.Data.SqlDbType]::NVarChar, -1)
    $cmd.Parameters['@UserSIDs'].Value = $UserSIDs
    $null = $cmd.Parameters.Add('@CollID', [System.Data.SqlDbType]::NVarChar, 8)
    $cmd.Parameters['@CollID'].Value = $CollID
    if ($Sql -match '@Filter\b') { $null = $cmd.Parameters.Add('@Filter', [System.Data.SqlDbType]::NVarChar, 20); $cmd.Parameters['@Filter'].Value = $Filter }
    if ($Sql -match '@Software\b') {
        $null = $cmd.Parameters.Add('@Software', [System.Data.SqlDbType]::NVarChar, 200); $cmd.Parameters['@Software'].Value = $Software
        if ($Filter -eq 'All' -and $Sql -match "N'Has'") { $cmd.Parameters['@Filter'].Value = 'Has' }
    }
    if ($Sql -match '@UserName\b') { $null = $cmd.Parameters.Add('@UserName', [System.Data.SqlDbType]::NVarChar, 200); $cmd.Parameters['@UserName'].Value = $UserName }
    if ($Sql -match '@Program\b') { $null = $cmd.Parameters.Add('@Program', [System.Data.SqlDbType]::NVarChar, 200); $cmd.Parameters['@Program'].Value = '' }
    foreach ($n in 'KB', 'Service', 'Folder', 'Item', 'Product', 'Flaw', 'Person', 'Find') {
        if ($Sql -match "@$n\b") { $null = $cmd.Parameters.Add("@$n", [System.Data.SqlDbType]::NVarChar, 200); $cmd.Parameters["@$n"].Value = '' }
    }
    if ($Sql -match '@Show\b') { $null = $cmd.Parameters.Add('@Show', [System.Data.SqlDbType]::NVarChar, 10); $cmd.Parameters['@Show'].Value = 'All' }
    if ($Sql -match '@AssignmentID\b') { $null = $cmd.Parameters.Add('@AssignmentID', [System.Data.SqlDbType]::NVarChar, 20); $cmd.Parameters['@AssignmentID'].Value = $script:AssignmentID }
    foreach ($kv in @(@('TargetBuild', '0'), @('IdleDays', '30'), @('WindowDays', '90'), @('LowGB', '10'), @('Days', '30'), @('WornBelow', '60'), @('UpDays', '14'), @('ReplaceYears', '5'), @('Price', ''), @('Owned', ''), @('Few', '2'), @('MinRam', '16'), @('MinMinutes', '120'), @('Seconds', '10'), @('Virtual', 'No'), @('Who', ''), @('GroupBy', 'BoundaryGroup'),
            @('Version', ''), @('UpdateID', ''), @('RecordID', ''), @('FromColl', 'SMS00001'), @('Part', 'Programs'), @('StartType', 'Any'), @('Component', 'SMS_EXECUTIVE'), @('MessageID', ''), @('App', ''), @('ErrorCode', ''), @('WindowColl', ''))) {
        if ($Sql -match "@$($kv[0])\b") { $null = $cmd.Parameters.Add("@$($kv[0])", [System.Data.SqlDbType]::NVarChar, 20); $cmd.Parameters["@$($kv[0])"].Value = $kv[1] }
    }
    if ($Sql -match '@DeviceName\b') { $null = $cmd.Parameters.Add('@DeviceName', [System.Data.SqlDbType]::NVarChar, 256); $cmd.Parameters['@DeviceName'].Value = $script:DeviceName }
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $reader = $cmd.ExecuteReader()
    $rows = 0
    try { do { while ($reader.Read()) { $rows++ } } while ($reader.NextResult()) } finally { $reader.Close() }
    $watch.Stop()
    $text = $script:messages -join "`n"
    $reads = 0; foreach ($m in [regex]::Matches($text, 'logical reads (\d+)')) { $reads += [int64]$m.Groups[1].Value }
    $cpu = 0; foreach ($m in [regex]::Matches($text, 'SQL Server Execution Times:\s*CPU time = (\d+) ms')) { $cpu += [int64]$m.Groups[1].Value }
    [pscustomobject]@{ Rows = $rows; ElapsedMs = [int]$watch.Elapsed.TotalMilliseconds; CpuMs = $cpu; LogicalReads = $reads }
}

$queryRoot = Join-Path $reports 'Queries'
$lines = New-Object System.Collections.Generic.List[object]
try {
    $info = $conn.CreateCommand()
    $info.CommandText = "SELECT CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(50)), (SELECT compatibility_level FROM sys.databases WHERE name = DB_NAME())"
    $r = $info.ExecuteReader(); $null = $r.Read(); $sqlVersion = $r.GetString(0); $compat = $r.GetValue(1); $r.Close()
    if (-not $DeviceName) {
        $pick = $conn.CreateCommand()
        $pick.CommandText = 'SELECT TOP (1) Name0 FROM dbo.fn_rbac_R_System(@UserSIDs) WHERE Client0 = 1 ORDER BY ResourceID'
        $null = $pick.Parameters.AddWithValue('@UserSIDs', $UserSIDs)
        $script:DeviceName = [string]$pick.ExecuteScalar()
    }
    if (-not $AssignmentID) {
        $pick = $conn.CreateCommand()
        $pick.CommandText = 'SELECT TOP (1) CAST(AssignmentID AS nvarchar(20)) FROM dbo.fn_rbac_DeploymentSummary(1033, @UserSIDs) WHERE FeatureType = 1 ORDER BY NumberTargeted DESC'
        $null = $pick.Parameters.AddWithValue('@UserSIDs', $UserSIDs)
        $script:AssignmentID = [string]$pick.ExecuteScalar()
    }
    Write-Host "SQL Server $sqlVersion, $Database at compatibility level $compat, collection $CollID, UserSIDs '$UserSIDs', $Repeat run(s) each." -ForegroundColor Cyan
    foreach ($f in Get-ChildItem -LiteralPath $queryRoot -Recurse -Filter '*.sql' | Sort-Object FullName) {
        $rel = $f.FullName.Substring($queryRoot.Length + 1) -replace '/', '\'
        if ($rel -eq '_Shared\AdminID.sql' -or $rel -like '*.cte.sql') { continue }
        $sql = Read-RptQuery $f.FullName
        $runs = @()
        try { for ($i = 0; $i -lt $Repeat; $i++) { $runs += Invoke-Timed $sql } }
        catch { $lines.Add([pscustomobject]@{ Query = $rel; Rows = ''; FastestMs = ''; SlowestMs = ''; CpuMs = ''; LogicalReads = ''; Note = 'ERROR: ' + $_.Exception.GetBaseException().Message }); Write-Host "ERROR $rel" -ForegroundColor Red; continue }
        $fast = $runs | Sort-Object ElapsedMs | Select-Object -First 1
        $slow = $runs | Sort-Object ElapsedMs | Select-Object -Last 1
        $note = if ($fast.ElapsedMs -gt 10000) { 'over the 10 s budget' } else { '' }
        $lines.Add([pscustomobject]@{ Query = $rel; Rows = $fast.Rows; FastestMs = $fast.ElapsedMs; SlowestMs = $slow.ElapsedMs; CpuMs = $fast.CpuMs; LogicalReads = $fast.LogicalReads; Note = $note })
        Write-Host ("{0,-45} rows {1,8}  fastest {2,7} ms  slowest {3,7} ms  reads {4,10}  {5}" -f $rel, $fast.Rows, $fast.ElapsedMs, $slow.ElapsedMs, $fast.LogicalReads, $note) -ForegroundColor $(if ($note) { 'Yellow' } else { 'Gray' })
    }
} finally { $conn.Close() }

$resultsDir = Join-Path $PSScriptRoot 'Results'
if (-not (Test-Path -LiteralPath $resultsDir)) { $null = New-Item -ItemType Directory -Path $resultsDir }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$md = @("# $($ReportsBrand.PackName) query timings, $stamp", '', "SQL Server $sqlVersion, database compatibility level $compat, collection $CollID, UserSIDs '$UserSIDs', $Repeat run(s) each. Numbers only; no data.", '',
        '| Query | Rows | Fastest ms | Slowest ms | CPU ms | Logical reads | Note |', '|---|---:|---:|---:|---:|---:|---|')
$md += $lines | ForEach-Object { "| $($_.Query) | $($_.Rows) | $($_.FastestMs) | $($_.SlowestMs) | $($_.CpuMs) | $($_.LogicalReads) | $($_.Note) |" }
$out = Join-Path $resultsDir "Timings-$Database-$stamp.md"
Set-Content -LiteralPath $out -Value $md -Encoding UTF8
$errors = @($lines | Where-Object { "$($_.Note)" -like 'ERROR*' }).Count
Write-Host "Written: $out" -ForegroundColor $(if ($errors) { 'Red' } else { 'Green' })
exit $errors
