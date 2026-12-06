#requires -Version 7.0
<#
.SYNOPSIS
  Times Bracecast PDF renders through the public API, as a customer sees them. Method: methods/pdf-speed.md.

.DESCRIPTION
  Sends the gallery's standard invoice (gallery/starters/invoice/standard: body.typ and sample-data.json) to
  POST /v1/render/pdf and times each call from when it is sent to when the whole answer is read.

    -Mode warm   one call that is thrown away, then -Count timed calls (default 100).
    -Mode cold   one timed call. Run it after the renderer has had no call for 20 minutes.
    -Records N   puts N copies of the sample invoice in one call (data.records): the batch benchmark.

  The key is read from the BRACECAST_API_KEY environment variable, never from a parameter, so it stays out of the
  shell's history. It must be a live key on a paid plan or an NFR licence: a test key's and the Free plan's PDFs are
  watermarked, which paying customers' are not, and the script refuses them. Every timed call is a billed render.

  Calls are spaced to stay under the plan's requestsPerMinute (contracts/plans.json), so no 429 or wait gets into
  the figures. Any answer other than 200 stops the run.

  Writes one JSON file per run to -Out: what was run, where, when, the engine versions the renderer answered with,
  every timing in milliseconds, and the median and p95. Nothing of the PDF is kept.

.EXAMPLE
  $env:BRACECAST_API_KEY = '<a live key>'   # paste it; don't save it in a file
  ./pdf-speed.ps1 -Mode warm
  ./pdf-speed.ps1 -Mode cold
  ./pdf-speed.ps1 -Mode warm -Records 100 -Count 10
#>
[CmdletBinding()]
param(
  [ValidateSet('warm', 'cold')] [string] $Mode = 'warm',
  [ValidateRange(1, 1000)] [int] $Count = 100,
  [ValidateRange(1, 500)] [int] $Records = 1,
  [string] $Api = 'https://api.bracecast.io',
  [string] $Out = (Join-Path $PSScriptRoot 'results'),
  # Runs the offline checks of the figures and the pacing, and calls nothing.
  [switch] $SelfTest
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
# Here, or in the public templates repo (scripts/publish-templates.ps1), where the starters sit beside benchmarks/
# and plans.json in it.
$invoice = @((Join-Path $repo 'gallery/starters/invoice/standard'), (Join-Path $PSScriptRoot '../starters/invoice/standard')) | Where-Object { Test-Path $_ } | Select-Object -First 1
$plansFile = @((Join-Path $repo 'contracts/plans.json'), (Join-Path $PSScriptRoot 'plans.json')) | Where-Object { Test-Path $_ } | Select-Object -First 1

. (Join-Path $PSScriptRoot 'stats.ps1')

# The least time between the starts of two calls that keeps a minute's calls under the limit, with one call spare.
function Get-Spacing([int] $requestsPerMinute) {
  if ($requestsPerMinute -lt 2) { throw "requestsPerMinute $requestsPerMinute leaves no room to pace." }
  return [math]::Ceiling(60000 / ($requestsPerMinute - 1))
}

# The request: the standard invoice's template, its sample record ($records copies of it, as data.records, for a
# batch) and its schema, which the renderer formats the money and dates (the _label fields the template reads) from.
# The starter ships fixed to en-US in America/Toronto, and the request says so, as a Template Version would. The
# files go in as they are: a ConvertFrom-Json round trip would turn their date strings into dates.
function Get-Body([int] $records) {
  $record = (Get-Content (Join-Path $invoice 'sample-data.json') -Raw).Trim()
  $data = if ($records -eq 1) { $record } else { '{"records":[' + ((1..$records | ForEach-Object { $record }) -join ',') + ']}' }
  $template = ConvertTo-Json (Get-Content (Join-Path $invoice 'body.typ') -Raw)
  $schema = (Get-Content (Join-Path $invoice 'schema.json') -Raw).Trim()
  return '{"template":' + $template + ',"data":' + $data + ',"schema":' + $schema + ',"locale":"en-US","timeZone":"America/Toronto"}'
}

if ($SelfTest) {
  $fail = @()
  $hundred = 1..100 | ForEach-Object { [double] $_ }
  if ((Get-Median $hundred) -ne 50.5) { $fail += 'median of 1..100' }
  if ((Get-Median @(3, 1, 2)) -ne 2) { $fail += 'median of an odd count' }
  if ((Get-Percentile $hundred 95) -ne 95) { $fail += 'p95 of 1..100' }
  if ((Get-Percentile @(7) 95) -ne 7) { $fail += 'p95 of one timing' }
  if ((Get-Percentile @(10, 20) 95) -ne 20) { $fail += 'p95 of two timings' }
  if ((Get-Spacing 120) -ne 505) { $fail += 'spacing for 120 a minute' }
  if ((Get-Spacing 30) -ne 2069) { $fail += 'spacing for 30 a minute' }
  $plans = (Get-Content $plansFile -Raw | ConvertFrom-Json).plans
  foreach ($p in $plans) { if ((60000 / (Get-Spacing $p.limits.requestsPerMinute)) -ge $p.limits.requestsPerMinute) { $fail += "pace for $($p.id)" } }
  $one = Get-Body 1 | ConvertFrom-Json -AsHashtable
  if ($one.template -ne (Get-Content (Join-Path $invoice 'body.typ') -Raw)) { $fail += 'the template as sent' }
  if (-not $one.data.invoicenumber -or -not $one.schema) { $fail += 'the record and schema as sent' }
  $batch = Get-Body 3 | ConvertFrom-Json -AsHashtable
  if ($batch.data.Keys.Count -ne 1 -or $batch.data.records.Count -ne 3) { $fail += 'the batch as sent' }
  if ($fail) { Write-Error "pdf-speed self-test failed: $($fail -join ', ')"; exit 1 }
  Write-Host 'pdf-speed self-test passed.'
  exit 0
}

$key = $env:BRACECAST_API_KEY
if (-not $key) { throw 'Set BRACECAST_API_KEY to a live key on a paid plan or an NFR licence.' }
$headers = @{ 'X-Api-Key' = $key }
$Api = $Api.TrimEnd('/')

# The key decides the plan, and the plan the pace. A watermarked PDF isn't what a paying customer gets.
$account = Invoke-RestMethod -Method Get -Uri "$Api/v1/account" -Headers $headers
if ($account.keyType -ne 'live') { throw 'This is a test key, whose PDFs are stamped TEST. Use a live key.' }
$plan = (Get-Content $plansFile -Raw | ConvertFrom-Json).plans | Where-Object id -EQ $account.plan
if (-not $plan) { throw "Plan $($account.plan) isn't in contracts/plans.json." }
if ($plan.limits.watermark) { throw "The $($account.plan) plan's PDFs are watermarked. Use a paid plan or an NFR licence." }
$spacing = Get-Spacing $plan.limits.requestsPerMinute

$bytes = [Text.Encoding]::UTF8.GetBytes((Get-Body $Records))

$client = [Net.Http.HttpClient]::new()
$client.Timeout = [TimeSpan]::FromSeconds(120)
# One call, timed from when it is sent until the whole answer is read. Returns the time and the answer.
function Send-Render {
  $req = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Post, "$Api/v1/render/pdf")
  $req.Headers.Add('X-Api-Key', $key)
  $req.Content = [Net.Http.ByteArrayContent]::new($bytes)
  $req.Content.Headers.ContentType = 'application/json'
  $clock = [Diagnostics.Stopwatch]::StartNew()
  $res = $client.SendAsync($req).GetAwaiter().GetResult()
  $text = $res.Content.ReadAsStringAsync().GetAwaiter().GetResult()
  $clock.Stop()
  if ([int] $res.StatusCode -ne 200) {
    $answer = try { $text | ConvertFrom-Json } catch { $null }
    throw "The renderer answered $([int] $res.StatusCode) $($answer.error): $($answer.message) (request $($answer.requestId)). The run is stopped."
  }
  return @{ ms = [math]::Round($clock.Elapsed.TotalMilliseconds, 1); answer = ($text | ConvertFrom-Json) }
}

$started = [DateTimeOffset]::UtcNow
$timings = [Collections.Generic.List[double]]::new()
$last = $null
$calls = if ($Mode -eq 'cold') { 1 } else { $Count + 1 }
for ($i = 0; $i -lt $calls; $i++) {
  if ($last) { $wait = $spacing - $last.ElapsedMilliseconds; if ($wait -gt 0) { Start-Sleep -Milliseconds $wait } }
  $last = [Diagnostics.Stopwatch]::StartNew()
  $r = Send-Render
  $first ??= $r.answer
  # The warm run's first call warms an instance and is thrown away.
  if ($Mode -eq 'cold' -or $i -gt 0) { $timings.Add($r.ms) }
  Write-Progress -Activity "pdf-speed $Mode" -Status "$($i + 1) of $calls" -PercentComplete (100 * ($i + 1) / $calls)
}
Write-Progress -Activity "pdf-speed $Mode" -Completed

$result = [ordered]@{
  benchmark   = if ($Records -gt 1) { 'batch' } else { 'pdf-speed' }
  tool        = 'bracecast'
  mode        = $Mode
  api         = $Api
  plan        = $account.plan
  records     = $Records
  pages       = $first.pages
  typstVersion = $first.typstVersion
  brcVersion  = $first.brcVersion
  spacingMs   = $spacing
}
Save-Result $result $timings $Out $started | Out-Null
