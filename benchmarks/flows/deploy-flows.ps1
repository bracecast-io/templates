#requires -Version 7.0
<#
.SYNOPSIS
  Adds the two invoice email flows (methods/invoice-email.md) to an org, off, with connection references to the
  connections you made in Power Automate. Running it again updates their definitions.

.PARAMETER Connections
  The connection names (IDs) from Power Automate's Connections page: Dataverse, Word Online (Business) and
  OneDrive for Business, all made by the flows' owner.
.PARAMETER Drive
  The OneDrive drive ID and the item ID of word/invoice-email.docx in it.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)] [string] $Org,
  [Parameter(Mandatory)] [string] $Tenant,
  [Parameter(Mandatory)] [string] $DataverseConnection,
  [Parameter(Mandatory)] [string] $WordConnection,
  [Parameter(Mandatory)] [string] $OneDriveConnection,
  [Parameter(Mandatory)] [string] $Drive,
  [Parameter(Mandatory)] [string] $File
)
$ErrorActionPreference = 'Stop'
$Org = $Org.TrimEnd('/')
$token = az account get-access-token --tenant $Tenant --resource $Org --query accessToken -o tsv
if ($LASTEXITCODE -or -not $token) { throw "az couldn't get a token for $Org. Run az login --tenant $Tenant." }
$headers = @{ Authorization = "Bearer $token"; Accept = 'application/json'; 'OData-Version' = '4.0' }
$api = "$Org/api/data/v9.2"
function Get-Rows([string] $path) { (Invoke-RestMethod "$api/$path" -Headers $headers).value }
function Send-Row([string] $method, [string] $path, [hashtable] $row) {
  $res = Invoke-WebRequest "$api/$path" -Method $method -Headers $headers -ContentType 'application/json; charset=utf-8' -Body ($row | ConvertTo-Json -Depth 5)
  return ($res.Headers['OData-EntityId'] -replace '.*\(([0-9a-f-]+)\)$', '$1')
}

$refs = [ordered]@{
  shared_commondataserviceforapps = @{ logical = 'brc_bench_dataverse'; connection = $DataverseConnection }
  shared_wordonlinebusiness       = @{ logical = 'brc_bench_word'; connection = $WordConnection }
  shared_onedriveforbusiness      = @{ logical = 'brc_bench_onedrive'; connection = $OneDriveConnection }
}
foreach ($apiName in $refs.Keys) {
  $r = $refs[$apiName]
  $row = @{ connectionreferencelogicalname = $r.logical; connectionreferencedisplayname = "Bracecast benchmark: $apiName"; connectorid = "/providers/Microsoft.PowerApps/apis/$apiName"; connectionid = $r.connection }
  $have = Get-Rows "connectionreferences?`$select=connectionreferenceid&`$filter=connectionreferencelogicalname eq '$($r.logical)'"
  if ($have) { Send-Row Patch "connectionreferences($($have[0].connectionreferenceid))" @{ connectionid = $r.connection } | Out-Null } else { Send-Row Post 'connectionreferences' $row | Out-Null }
}

$flows = [ordered]@{ 'Bracecast benchmark: invoice email, Word' = 'word-invoice-email.json'; 'Bracecast benchmark: invoice email, Bracecast' = 'bracecast-invoice-email.json' }
foreach ($name in $flows.Keys) {
  $definition = (Get-Content (Join-Path $PSScriptRoot $flows[$name]) -Raw).Replace('{{drive}}', $Drive).Replace('{{file}}', $File) | ConvertFrom-Json -AsHashtable
  $used = $refs.Keys | Where-Object { (Get-Content (Join-Path $PSScriptRoot $flows[$name]) -Raw).Contains("""$_""") }
  $connectionReferences = [ordered]@{}
  foreach ($apiName in $used) { $connectionReferences[$apiName] = @{ runtimeSource = 'embedded'; connection = @{ connectionReferenceLogicalName = $refs[$apiName].logical }; api = @{ name = $apiName } } }
  $clientdata = @{ properties = @{ connectionReferences = $connectionReferences; definition = $definition }; schemaVersion = '1.0.0.0' } | ConvertTo-Json -Depth 50 -Compress
  $have = Get-Rows "workflows?`$select=workflowid,statecode&`$filter=name eq '$name' and category eq 5"
  if ($have) {
    $id = $have[0].workflowid
    if ($have[0].statecode -eq 1) { Send-Row Patch "workflows($id)" @{ statecode = 0; statuscode = 1 } | Out-Null }
    Send-Row Patch "workflows($id)" @{ clientdata = $clientdata } | Out-Null
  } else {
    $id = Send-Row Post 'workflows' @{ name = $name; category = 5; type = 1; primaryentity = 'none'; clientdata = $clientdata; description = 'methods/invoice-email.md in the Bracecast repository' }
  }
  "$id $name"
}
