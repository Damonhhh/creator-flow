param(
  [Parameter(Mandatory = $true)]
  [string]$VideoDir,

  [Parameter(Mandatory = $true)]
  [string]$VideoPath,
  [string]$QaReport = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$videoRoot = (Resolve-Path -LiteralPath $VideoDir -ErrorAction Stop).Path
$resolvedVideo = (Resolve-Path -LiteralPath $VideoPath -ErrorAction Stop).Path
$reviewDir = Join-Path $videoRoot "review"
if (-not (Test-Path -LiteralPath $reviewDir)) {
  throw "Review directory missing: $reviewDir"
}

function Read-Field([string]$Body, [string]$Name) {
  $pattern = '(?im)^[ \t]*(?:-[ \t]+)?' + [regex]::Escape($Name) + '[ \t]*:[ \t]*([^\r\n]*)'
  $fields = [regex]::Matches($Body, $pattern)
  if ($fields.Count -ne 1) { throw "Expected exactly one '$Name' field." }
  return $fields[0].Groups[1].Value.Trim().Trim('`').Trim('*')
}

$videoHash = (Get-FileHash -LiteralPath $resolvedVideo -Algorithm SHA256).Hash
if (-not $QaReport) { $QaReport = Join-Path $reviewDir "draft-qa-report.md" }
$report = Get-Content -LiteralPath $QaReport -Raw -Encoding UTF8
if ((Read-Field $report 'Candidate SHA256') -ne $videoHash -or
    [regex]::Matches($report, '(?m)^## Issues\r?$').Count -ne 1 -or
    $report -notmatch '(?m)^## Issues\s*-\s*PASS\s*(?=^## |\z)') {
  throw "Run draft QA again. A passing report for the current render is required: $QaReport"
}

$records = @(Get-ChildItem -LiteralPath $reviewDir -Filter "human-visual-review-v*.md" -File -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTimeUtc -Descending)
if ($records.Count -eq 0) {
  throw "Missing human visual review: review\human-visual-review-vNN.md"
}

$latest = $records[0]
$text = Get-Content -LiteralPath $latest.FullName -Raw -Encoding UTF8
if ((Read-Field $text 'Status') -ne 'PASS' -or
    $text -match '(?im)^[ \t]*(?:-[ \t]*)?[^:\r\n]+:[ \t]*\**(?:REJECTED|FAIL|FAILED|SUPERSEDED|BLOCKED|PENDING)\b') {
  throw "Latest human visual review is not passing: $($latest.FullName)"
}
if ((Read-Field $text 'Candidate SHA256') -ne $videoHash) {
  throw "Human visual review is stale or belongs to another render. Expected SHA256 $videoHash in $($latest.FullName)"
}

$requiredChecks = @(
  "First visible frame",
  "Subtitle readability",
  "Evidence readability",
  "Visual-task coverage",
  "Blank media slots",
  "Transition artifacts",
  "Static-card duration",
  "Audio review",
  "Closing beat"
)
foreach ($check in $requiredChecks) {
  $value = Read-Field $text $check
  if ($value -notmatch '^PASS(?:\s|$)' -and
      -not ($check -in @('Subtitle readability','Evidence readability','Transition artifacts','Static-card duration') -and $value -match '^N/A\s+\S')) {
    throw "Incomplete human review check '$check': $($latest.FullName)"
  }
}

$playback = Read-Field $text 'Continuous 1x playback with sound'
if ($playback -eq 'USER_WAIVED') {
  $waiver = Get-Content -LiteralPath (Join-Path $reviewDir 'audiovisual-review-waiver.json') -Raw -Encoding UTF8 | ConvertFrom-Json
  if ($waiver.schemaVersion -ne 'audiovisual-review-waiver-v1' -or
      $waiver.authorized -isnot [bool] -or -not $waiver.authorized -or
      $waiver.scope -ne 'continuous-1x-audiovisual' -or
      $waiver.userQuote -isnot [string] -or [string]::IsNullOrWhiteSpace($waiver.userQuote) -or
      $waiver.videoSha256 -isnot [string] -or $waiver.videoSha256 -ne $videoHash -or
      (Resolve-Path -LiteralPath $waiver.videoRoot).Path -cne $videoRoot) {
    throw "Invalid or stale audiovisual waiver."
  }
  $playbackStatus = 'USER_WAIVED'
} elseif ($playback -match '^PASS\s+\d{2,}:[0-5]\d\s+\S') {
  $playbackStatus = 'PASS'
} else {
  throw "Missing continuous playback review. Record PASS mm:ss followed by an observation."
}

$images = [regex]::Matches($text, '(?im)^[ \t]*-[ \t]*Evidence files opened:[ \t]*([^\r\n]*)')
if (-not $images.Count) { throw "Missing opened image evidence." }
foreach ($image in $images) {
  $relative = $image.Groups[1].Value.Trim().Trim('`') -replace '\\','/'
  if ($relative -notmatch '^review/.+\.(png|jpe?g)$' -or $relative -match '(^|/)\.\.(/|$)') {
    throw "Expected one project-relative review image per line: $relative"
  }
  $path = Join-Path $videoRoot $relative
  if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -eq 0) {
    throw "Missing or empty image evidence: $relative"
  }
}

[ordered]@{
  status = "PASS"
  reviewPath = $latest.FullName
  reviewedVideo = $resolvedVideo
  reviewedVideoSha256 = $videoHash
  audiovisualReview = $playbackStatus
  reviewedAt = $latest.LastWriteTime.ToString("o")
} | ConvertTo-Json -Depth 4
