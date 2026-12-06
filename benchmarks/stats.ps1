# The figures every benchmark script reports, dot-sourced by them. pdf-speed.ps1 -SelfTest checks them.

# The value at or below which p percent of the timings fall, by nearest rank: a figure that was measured, not one
# made between two measurements.
function Get-Percentile([double[]] $ms, [double] $p) {
  if ($ms.Count -eq 0) { throw 'No timings.' }
  $sorted = @($ms | Sort-Object)
  $rank = [math]::Ceiling($p / 100 * $sorted.Count)
  return $sorted[[math]::Max($rank, 1) - 1]
}

# The median: the middle timing, or the mean of the two middle ones.
function Get-Median([double[]] $ms) {
  if ($ms.Count -eq 0) { throw 'No timings.' }
  $sorted = @($ms | Sort-Object)
  $mid = [math]::Floor($sorted.Count / 2)
  if ($sorted.Count % 2) { return $sorted[$mid] }
  return ($sorted[$mid - 1] + $sorted[$mid]) / 2
}

# A run's result file: what was measured, the timings and their figures, written to $out. Returns the file.
function Save-Result([System.Collections.Specialized.OrderedDictionary] $result, [double[]] $timings, [string] $out, [DateTimeOffset] $started) {
  $inv = [Globalization.CultureInfo]::InvariantCulture
  $result.date = $started.ToString('yyyy-MM-ddTHH:mm:ssZ', $inv)
  $result.calls = $timings.Count
  $result.medianMs = Get-Median $timings
  $result.p95Ms = Get-Percentile $timings 95
  $result.minMs = ($timings | Measure-Object -Minimum).Minimum
  $result.maxMs = ($timings | Measure-Object -Maximum).Maximum
  $result.timingsMs = $timings
  New-Item -ItemType Directory -Force $out | Out-Null
  $file = Join-Path $out "$($result.benchmark)-$($result.tool)-$($result.mode)-$($started.ToString('yyyyMMddTHHmmssZ', $inv)).json"
  $result | ConvertTo-Json -Depth 4 | Set-Content -Encoding utf8NoBOM $file
  Write-Host "$($result.benchmark) $($result.tool) $($result.mode): median $($result.medianMs) ms, p95 $($result.p95Ms) ms over $($result.calls) calls. Written to $file"
  return $file
}
