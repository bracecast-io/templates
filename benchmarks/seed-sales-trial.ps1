#requires -Version 7.0
<#
.SYNOPSIS
  Creates the invoices and orders the Word, SSRS, batch and flow benchmarks run on, in a Dynamics 365 Sales trial org.

.DESCRIPTION
  A Sales trial org has few or no invoices and orders, so the benchmarks make their own: -Invoices invoices and -Orders
  orders, each named "Bracecast benchmark <n>", for the org's accounts in turn, each with two lines: a catalog product
  from the org's first price list and a write-in line. The same records every time, so runs on different days compare.
  Records that already exist by name are left as they are; running it again adds only what is missing.

  Signs in with the Azure CLI (az login to the org's tenant first). Nothing outside the org is called.

.EXAMPLE
  ./seed-sales-trial.ps1 -Org https://contoso-trial.crm.dynamics.com -Tenant <tenant id>
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)] [string] $Org,
  [Parameter(Mandatory)] [string] $Tenant,
  [ValidateRange(0, 500)] [int] $Invoices = 100,
  [ValidateRange(0, 500)] [int] $Orders = 20
)
$ErrorActionPreference = 'Stop'
$Org = $Org.TrimEnd('/')
$token = az account get-access-token --tenant $Tenant --resource $Org --query accessToken -o tsv
if ($LASTEXITCODE -or -not $token) { throw "az couldn't get a token for $Org in tenant $Tenant. Run az login --tenant $Tenant." }
$headers = @{ Authorization = "Bearer $token"; Accept = 'application/json'; 'OData-Version' = '4.0' }
$api = "$Org/api/data/v9.2"
function Get-Rows([string] $path) { (Invoke-RestMethod "$api/$path" -Headers $headers).value }
function New-Row([string] $set, [hashtable] $row) {
  $res = Invoke-WebRequest "$api/$set" -Method Post -Headers $headers -ContentType 'application/json; charset=utf-8' -Body ($row | ConvertTo-Json -Depth 5)
  return ($res.Headers['OData-EntityId'] -replace '.*\(([0-9a-f-]+)\)$', '$1')
}

$priceList = (Get-Rows 'pricelevels?$select=name,_transactioncurrencyid_value&$orderby=name&$top=1')[0]
if (-not $priceList) { throw 'The org has no price list.' }
$items = Get-Rows "productpricelevels?`$select=_productid_value,_uomid_value,amount&`$filter=_pricelevelid_value eq $($priceList.pricelevelid)&`$orderby=amount"
if (-not $items) { throw "Price list $($priceList.name) has no products." }
$accounts = Get-Rows 'accounts?$select=name&$filter=statecode eq 0&$orderby=name'
$writeIns = 'Installation (half day)', 'Training session', 'Extended warranty, 1 year', 'Delivery'

function Add-Documents([string] $set, [string] $lines, [string] $parent, [int] $count) {
  $have = @((Get-Rows "$set`?`$select=name&`$filter=startswith(name,'Bracecast benchmark ')").name | Where-Object { $_ })
  $made = 0
  for ($n = 1; $n -le $count; $n++) {
    $name = 'Bracecast benchmark {0:000}' -f $n
    if ($have -contains $name) { continue }
    $account = $accounts[($n - 1) % $accounts.Count]
    $id = New-Row $set @{
      name = $name
      "customerid_account@odata.bind" = "/accounts($($account.accountid))"
      "pricelevelid@odata.bind" = "/pricelevels($($priceList.pricelevelid))"
      "transactioncurrencyid@odata.bind" = "/transactioncurrencies($($priceList._transactioncurrencyid_value))"
    }
    $item = $items[($n - 1) % $items.Count]
    New-Row $lines @{
      "$parent@odata.bind" = "/$set($id)"
      "productid@odata.bind" = "/products($($item._productid_value))"
      "uomid@odata.bind" = "/uoms($($item._uomid_value))"
      quantity = 1 + ($n % 3)
    } | Out-Null
    New-Row $lines @{
      "$parent@odata.bind" = "/$set($id)"
      isproductoverridden = $true; ispriceoverridden = $true
      productdescription = $writeIns[($n - 1) % $writeIns.Count]
      quantity = 1; priceperunit = 250 * (1 + ($n % 4))
    } | Out-Null
    $made++
  }
  Write-Host "$set`: $made made, $($have.Count) already there."
}

Add-Documents 'invoices' 'invoicedetails' 'invoiceid' $Invoices
Add-Documents 'salesorders' 'salesorderdetails' 'salesorderid' $Orders
