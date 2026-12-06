#requires -Version 7.0
<#
.SYNOPSIS
  Adds invoice.rdl to a Dynamics 365 org as the report "Bracecast benchmark invoice", shown on invoice records under
  Run Report, or replaces its definition when it is there already. Prints the report's ID.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)] [string] $Org,
  [Parameter(Mandatory)] [string] $Tenant
)
$ErrorActionPreference = 'Stop'
$Org = $Org.TrimEnd('/')
$token = az account get-access-token --tenant $Tenant --resource $Org --query accessToken -o tsv
if ($LASTEXITCODE -or -not $token) { throw "az couldn't get a token for $Org. Run az login --tenant $Tenant." }
$headers = @{ Authorization = "Bearer $token"; Accept = 'application/json'; 'OData-Version' = '4.0' }
$api = "$Org/api/data/v9.2"
$name = 'Bracecast benchmark invoice'
$row = @{ name = $name; bodytext = Get-Content (Join-Path $PSScriptRoot 'invoice.rdl') -Raw; filename = 'invoice.rdl'; reporttypecode = 1; languagecode = 1033; ispersonal = $false }

$existing = (Invoke-RestMethod "$api/reports?`$select=name&`$filter=name eq '$name'" -Headers $headers).value
if ($existing) {
  $id = $existing[0].reportid
  Invoke-RestMethod "$api/reports($id)" -Method Patch -Headers $headers -ContentType 'application/json; charset=utf-8' -Body ($row | ConvertTo-Json) | Out-Null
} else {
  $res = Invoke-WebRequest "$api/reports" -Method Post -Headers $headers -ContentType 'application/json; charset=utf-8' -Body ($row | ConvertTo-Json)
  $id = $res.Headers['OData-EntityId'] -replace '.*\(([0-9a-f-]+)\)$', '$1'
}
# Related record type invoice, and shown in forms: Run Report on an invoice lists it.
if (-not (Invoke-RestMethod "$api/reportentities?`$filter=_reportid_value eq $id" -Headers $headers).value) {
  Invoke-WebRequest "$api/reportentities" -Method Post -Headers $headers -ContentType 'application/json' -Body (@{ 'reportid@odata.bind' = "/reports($id)"; objecttypecode = 'invoice'; isfilterable = $true } | ConvertTo-Json) | Out-Null
}
if (-not (Invoke-RestMethod "$api/reportvisibilities?`$filter=_reportid_value eq $id" -Headers $headers).value) {
  Invoke-WebRequest "$api/reportvisibilities" -Method Post -Headers $headers -ContentType 'application/json' -Body (@{ 'reportid@odata.bind' = "/reports($id)"; visibilitycode = 2 } | ConvertTo-Json) | Out-Null
}
$id
