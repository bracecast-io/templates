#requires -Version 7.0
<#
.SYNOPSIS
  Times a Dynamics 365 Word template exported to PDF: the Word side of the PDF speed and batch benchmarks.
  Methods: methods/pdf-speed.md, methods/batch.md.

.DESCRIPTION
  Calls ExportPdfDocument, the Dataverse action behind Sales' Export to PDF, with the org's Invoice Word template on
  invoices made by seed-sales-trial.ps1 ("Bracecast benchmark 001" and on). Each call is timed from when it is sent
  until the whole answer, PDF included, is read, as pdf-speed.ps1 times Bracecast.

    -Mode warm   one call thrown away, then -Count timed calls (default 100) on invoice 001.
    -Mode cold   one timed call. Run it after the org has had no use for 20 minutes.
    -Records N   N invoices (001 to N), one export each, timed together: the batch benchmark. ExportPdfDocument
                 makes one record's PDF per call, so this leaves N files, not one.

  Signs in with the Azure CLI as you (az login to the org's tenant first). Calls are one after another, well under
  Dataverse's service protection limits. Writes one JSON file per run to -Out.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)] [string] $Org,
  [Parameter(Mandatory)] [string] $Tenant,
  [ValidateSet('warm', 'cold')] [string] $Mode = 'warm',
  [ValidateRange(1, 1000)] [int] $Count = 100,
  [ValidateRange(1, 500)] [int] $Records = 1,
  [string] $Template = 'Invoice',
  [string] $Out = (Join-Path $PSScriptRoot 'results')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'stats.ps1')
$Org = $Org.TrimEnd('/')
$token = az account get-access-token --tenant $Tenant --resource $Org --query accessToken -o tsv
if ($LASTEXITCODE -or -not $token) { throw "az couldn't get a token for $Org in tenant $Tenant. Run az login --tenant $Tenant." }
$api = "$Org/api/data/v9.2"
$headers = @{ Authorization = "Bearer $token"; Accept = 'application/json'; 'OData-Version' = '4.0' }

$tpl = (Invoke-RestMethod "$api/documenttemplates?`$select=name&`$filter=name eq '$Template' and associatedentitytypecode eq 'invoice' and documenttype eq 2" -Headers $headers).value
if (@($tpl).Count -ne 1) { throw "Expected one Word template named $Template for invoices; found $(@($tpl).Count)." }
$names = 1..$Records | ForEach-Object { "'Bracecast benchmark {0:000}'" -f $_ }
$invoices = (Invoke-RestMethod "$api/invoices?`$select=name&`$filter=Microsoft.Dynamics.CRM.In(PropertyName='name',PropertyValues=[$($names -join ',')])&`$orderby=name" -Headers $headers).value
if (@($invoices).Count -ne $Records) { throw "Found $(@($invoices).Count) of the $Records benchmark invoices. Run seed-sales-trial.ps1." }
$typeCode = (Invoke-RestMethod "$api/EntityDefinitions(LogicalName='invoice')?`$select=ObjectTypeCode" -Headers $headers).ObjectTypeCode

# ExportPdfDocument makes one record's PDF: given several in SelectedRecords it returns the first one's (tried
# 2026-11-22), so a batch is one call per invoice, timed together, and leaves N files.
$bodies = @($invoices | ForEach-Object {
  # The comma keeps each body one array: a pipeline would unroll it into bytes.
  , [Text.Encoding]::UTF8.GetBytes((@{
    EntityTypeCode   = $typeCode
    SelectedTemplate = @{ '@odata.type' = 'Microsoft.Dynamics.CRM.documenttemplate'; documenttemplateid = $tpl[0].documenttemplateid }
    SelectedRecords  = ConvertTo-Json -Compress @("{$($_.invoiceid)}")
  } | ConvertTo-Json -Depth 4 -Compress))
})

$client = [Net.Http.HttpClient]::new()
$client.Timeout = [TimeSpan]::FromMinutes(10)
function Send-Export([byte[]] $bytes) {
  $req = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Post, "$api/ExportPdfDocument")
  $req.Headers.Add('Authorization', "Bearer $token")
  $req.Headers.Add('OData-Version', '4.0')
  $req.Content = [Net.Http.ByteArrayContent]::new($bytes)
  $req.Content.Headers.ContentType = 'application/json'
  $clock = [Diagnostics.Stopwatch]::StartNew()
  $res = $client.SendAsync($req).GetAwaiter().GetResult()
  $text = $res.Content.ReadAsStringAsync().GetAwaiter().GetResult()
  $clock.Stop()
  if ([int] $res.StatusCode -ne 200) { throw "ExportPdfDocument answered $([int] $res.StatusCode): $($text.Substring(0, [math]::Min(500, $text.Length))). The run is stopped." }
  $pdf = [Convert]::FromBase64String(($text | ConvertFrom-Json).PdfFile)
  return @{ ms = [math]::Round($clock.Elapsed.TotalMilliseconds, 1); bytes = $pdf.Length; pages = ([regex]::Matches([Text.Encoding]::ASCII.GetString($pdf), '/Type\s*/Page[^s]')).Count }
}

$started = [DateTimeOffset]::UtcNow
$timings = [Collections.Generic.List[double]]::new()
$calls = if ($Mode -eq 'cold') { 1 } else { $Count + 1 }
for ($i = 0; $i -lt $calls; $i++) {
  # One timing: every invoice's export, one after another.
  $ms = 0; $pages = 0
  foreach ($b in $bodies) { $r = Send-Export $b; $ms += $r.ms; $pages += $r.pages; $first ??= $r }
  if ($Mode -eq 'cold' -or $i -gt 0) { $timings.Add([math]::Round($ms, 1)) }
  Write-Progress -Activity "word-pdf-speed $Mode" -Status "$($i + 1) of $calls" -PercentComplete (100 * ($i + 1) / $calls)
}
Write-Progress -Activity "word-pdf-speed $Mode" -Completed

$result = [ordered]@{
  benchmark = if ($Records -gt 1) { 'batch' } else { 'pdf-speed' }
  tool      = 'word-template'
  mode      = $Mode
  org       = $Org
  template  = $Template
  records   = $Records
  callsPerTiming = $Records
  files     = $Records
  pages     = $pages
  pdfBytes  = $first.bytes
}
Save-Result $result $timings $Out $started | Out-Null
