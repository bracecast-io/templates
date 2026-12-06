#requires -Version 7.0
<#
.SYNOPSIS
  Runs every Bracecast side of the benchmarks in one go: PDF speed warm, batch warm, then 20 minutes with no call, then
  PDF speed cold. About 1,200 billed renders. Method: methods/pdf-speed.md and methods/batch.md.

.DESCRIPTION
  Asks for the key without showing it, unless BRACECAST_API_KEY is already set, and keeps it in this process only.
  Pressing Enter at the prompt takes it from the clipboard instead (the portal's Copy), and clears the clipboard.
  Results go to results/, one file per run.
#>
[CmdletBinding()]
param(
  [string] $Api = 'https://api.bracecast.io',
  # The cold call waits 20 minutes after the batch, or until this time if it is later: when something else, such as
  # the invoice email flows, renders in the meantime.
  [DateTimeOffset] $ColdNotBefore = [DateTimeOffset]::MinValue,
  # Only the cold call: at -ColdNotBefore, or at once when that has passed. For a cold call taken again.
  [switch] $ColdOnly
)
$ErrorActionPreference = 'Stop'
$speed = Join-Path $PSScriptRoot 'pdf-speed.ps1'
$asked = -not $env:BRACECAST_API_KEY
if ($asked) {
  $secure = Read-Host 'A live key on a paid plan or an NFR licence (not shown; Enter alone takes it from the clipboard)' -AsSecureString
  $env:BRACECAST_API_KEY = [Net.NetworkCredential]::new('', $secure).Password
  if (-not $env:BRACECAST_API_KEY) {
    $env:BRACECAST_API_KEY = (Get-Clipboard -Raw)?.Trim()
    Set-Clipboard -Value ' '  # the key doesn't stay on the clipboard
    if (-not $env:BRACECAST_API_KEY) { throw 'No key typed and none on the clipboard.' }
  }
}
try {
  $until = $ColdNotBefore
  if (-not $ColdOnly) {
    & $speed -Mode warm -Api $Api
    & $speed -Mode warm -Records 100 -Count 10 -Api $Api
    # Cold means no call for 20 minutes. Someone else's call in that time would make it warm, which the figure can't show.
    if ([DateTimeOffset]::Now.AddMinutes(20) -gt $until) { $until = [DateTimeOffset]::Now.AddMinutes(20) }
  }
  $wait = [math]::Ceiling(($until - [DateTimeOffset]::Now).TotalSeconds)
  if ($wait -gt 0) {
    Write-Host "Waiting until $($until.ToLocalTime().ToString('HH:mm')) for the cold call. Don't call the renderer meanwhile."
    Start-Sleep -Seconds $wait
  }
  & $speed -Mode cold -Api $Api
} finally {
  if ($asked) { $env:BRACECAST_API_KEY = $null }
}
