#requires -Version 7.0
<#
.SYNOPSIS
  Runs one of the invoice email flows on benchmark invoices, one at a time, and records each run from the flow's
  run history (methods/invoice-email.md): its duration and whether it succeeded.

.DESCRIPTION
  Turns the named flow on and the other benchmark flow off, changes each invoice's Description 30 seconds apart, then
  reads the runs back from the flowrun table. Turns the flow off at the end. Writes
  results/invoice-email-<tool>-<time>.json.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)] [string] $Org,
  [Parameter(Mandatory)] [string] $Tenant,
  [Parameter(Mandatory)] [ValidateSet('word', 'bracecast')] [string] $Flow,
  [int] $From = 1,
  [int] $To = 20,
  [string] $Out = (Join-Path (Split-Path -Parent $PSScriptRoot) 'results')
)
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'stats.ps1')
$Org = $Org.TrimEnd('/')
$token = az account get-access-token --tenant $Tenant --resource $Org --query accessToken -o tsv
if ($LASTEXITCODE -or -not $token) { throw "az couldn't get a token for $Org. Run az login --tenant $Tenant." }
$headers = @{ Authorization = "Bearer $token"; Accept = 'application/json'; 'OData-Version' = '4.0' }
$api = "$Org/api/data/v9.2"
function Get-Rows([string] $path) { (Invoke-RestMethod "$api/$path" -Headers $headers).value }
function Set-Row([string] $path, [hashtable] $row) { Invoke-RestMethod "$api/$path" -Method Patch -Headers $headers -ContentType 'application/json' -Body ($row | ConvertTo-Json) | Out-Null }

$names = @{ word = 'Bracecast benchmark: invoice email, Word'; bracecast = 'Bracecast benchmark: invoice email, Bracecast' }
$ids = @{}
foreach ($k in $names.Keys) { $ids[$k] = @(Get-Rows "workflows?`$select=workflowid,statecode&`$filter=name eq '$($names[$k])' and category eq 5")[0] }
foreach ($k in $names.Keys) {
  $on = $k -eq $Flow
  if (($ids[$k].statecode -eq 1) -ne $on) { Set-Row "workflows($($ids[$k].workflowid))" @{ statecode = [int] $on; statuscode = if ($on) { 2 } else { 1 } } }
}
$flowId = $ids[$Flow].workflowid
Start-Sleep -Seconds 30  # a trigger just turned on takes a moment to subscribe

# One invoice every 30 seconds, so runs never overlap (each takes seconds), without waiting on the flowrun table, whose
# rows arrive minutes after a run ends. Then the finished runs are read back, in order of start.
$count = $To - $From + 1
$since = [DateTimeOffset]::UtcNow.AddSeconds(-2).ToString('yyyy-MM-ddTHH:mm:ssZ')
try {
  for ($n = $From; $n -le $To; $n++) {
    $invoice = @(Get-Rows "invoices?`$select=invoiceid&`$filter=name eq '$('Bracecast benchmark {0:000}' -f $n)'")[0]
    Set-Row "invoices($($invoice.invoiceid))" @{ description = "Benchmark run $([DateTimeOffset]::UtcNow.ToString('o'))" }
    Write-Host ('{0:000}: started' -f $n)
    if ($n -lt $To) { Start-Sleep -Seconds 30 }
  }
  $found = @()
  $deadline = (Get-Date).AddMinutes(30)
  while ($found.Count -lt $count -and (Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 30
    $found = @(Get-Rows "flowruns?`$select=name,status,starttime,endtime,duration&`$filter=_workflow_value eq $flowId and starttime ge $since and endtime ne null&`$orderby=starttime asc")
    Write-Host "$($found.Count) of $count runs recorded"
  }
  if ($found.Count -ne $count) { throw "$($found.Count) runs recorded for $count invoices within 30 minutes." }
} finally {
  Set-Row "workflows($flowId)" @{ statecode = 0; statuscode = 1 }
}
$runs = for ($i = 0; $i -lt $count; $i++) {
  $run = $found[$i]
  [ordered]@{ invoice = $From + $i; run = $run.name; status = $run.status; start = $run.starttime; end = $run.endtime; durationMs = $run.duration }
}
$failed = @($runs | Where-Object { $_.status -ne 'Succeeded' })
if ($failed) { throw "$($failed.Count) runs didn't succeed: $(($failed | ForEach-Object { $_.run }) -join ', ')." }

$started = [DateTimeOffset]::Parse($runs[0].start)
$result = [ordered]@{ benchmark = 'invoice-email'; tool = if ($Flow -eq 'word') { 'word-template' } else { 'bracecast' }; mode = 'runs'; org = $Org; flow = $names[$Flow]; invoices = "$From-$To"; runs = $runs }
Save-Result $result ([double[]] @($runs | ForEach-Object { $_.durationMs })) $Out $started | Out-Null
