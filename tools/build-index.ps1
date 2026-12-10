<#
.SYNOPSIS
  Builds index.txt, the package index that "nkcmd pm find/add/up/self-update" reads.

.DESCRIPTION
  Packages are GitHub repositories with the topic "nkcmd-package" and a release asset "*.nkpkg".
  Every asset is downloaded and checked: only ":nkcmd-idx:" and ":nkcmd:" lines, one package id,
  the owner's own namespace, and every build decodes to its SHA-256. Broken packages are reported
  and left out. The core line comes from nkcmd.cmd itself.

  Index line: <owner>/<name> <version> <sha256 of the .nkpkg> <url> <description>
  Core line:  nkcmd <version> <sha256 of nkcmd.cmd> <url>
  The file has CRLF line ends and no timestamps, so an unchanged index is byte-for-byte the same.

.PARAMETER Entries
  A JSON file with [{owner, repo, description, url}] used instead of the GitHub search (tests).

.PARAMETER Full
  Also write nkcmd.cmd with every package of the own owner added (other owners may reuse names).
#>
param(
  [string]$Out = "index.txt",
  [string]$Core = "nkcmd.cmd",
  [string]$CoreUrl = "https://raw.githubusercontent.com/slnknrr-dev/nkcmd-cli-in-batchfile-for-sysadmin/main/nkcmd.cmd",
  [string]$Owner = "slnknrr-dev",
  [string]$Topic = "nkcmd-package",
  [string]$Entries = "",
  [string]$Full = ""
)
$ErrorActionPreference = "Stop"
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 } catch {}

function Get-Sha256([byte[]]$bytes) {
  $h = [Security.Cryptography.SHA256]::Create().ComputeHash($bytes)
  return -join ($h | ForEach-Object { $_.ToString("x2") })
}
function Get-Bytes([string]$url) {
  $w = New-Object Net.WebClient
  if ($env:GITHUB_TOKEN -and $url -like "https://api.github.com/*") { $w.Headers.Add("Authorization", "Bearer $env:GITHUB_TOKEN") }
  $w.Headers.Add("User-Agent", "nkcmd-index")
  return $w.DownloadData($url)
}
function Get-Json([string]$url) {
  $text = [Text.Encoding]::UTF8.GetString((Get-Bytes $url))
  return ($text | ConvertFrom-Json)
}
function Get-Clean([string]$s) {
  if (-not $s) { return "-" }
  $s = $s -replace '[^\x20-\x7E]', '?' -replace '[&|<>^%!"]', ' ' -replace '\s+', ' '
  $s = $s.Trim()
  if (-not $s) { return "-" }
  return $s
}
function Find-Packages {
  if ($Entries) { return @(Get-Content -Raw $Entries | ConvertFrom-Json) }
  $list = @()
  $found = Get-Json "https://api.github.com/search/repositories?q=topic:$Topic&per_page=100"
  foreach ($r in $found.items) {
    if ($r.fork -or $r.archived) { continue }
    try { $rel = Get-Json "https://api.github.com/repos/$($r.full_name)/releases/latest" } catch { Write-Warning "$($r.full_name): no release"; continue }
    $asset = @($rel.assets | Where-Object { $_.name -like "*.nkpkg" })[0]
    if (-not $asset) { Write-Warning "$($r.full_name): no .nkpkg asset in $($rel.tag_name)"; continue }
    $list += [pscustomobject]@{ owner = $r.owner.login; repo = $r.name; description = $r.description; url = $asset.browser_download_url }
  }
  return $list
}

# Returns @{ id; name; version; lines } or throws with the reason.
function Test-Package([byte[]]$bytes, [string]$pkgOwner) {
  $text = [Text.Encoding]::ASCII.GetString($bytes)
  $lines = @($text -split "`r?`n" | Where-Object { $_ -ne "" })
  if (-not $lines.Count) { throw "empty" }
  foreach ($l in $lines) { if (-not ($l.StartsWith(":nkcmd-idx:") -or $l.StartsWith(":nkcmd:"))) { throw "foreign line: $($l.Substring(0, [Math]::Min(40, $l.Length)))" } }
  $keys = @($lines | Where-Object { $_.StartsWith(":nkcmd-idx:") } | ForEach-Object { $_.Split(":")[2] })
  if (-not $keys.Count) { throw "no :nkcmd-idx: line" }
  $ids = @{}; $vers = @{}
  foreach ($k in $keys) {
    if ($k -notmatch '^(?<id>[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)?)@(?<ver>\d+\.\d+\.\d+)\+(?<eng>js|ps|vbs)=(?<sha>[0-9a-f]{64})$') { throw "bad key $k" }
    $ids[$Matches.id] = 1; $vers[$Matches.ver] = 1
    $sha = $Matches.sha
    $prefix = ":nkcmd:" + $k + ":"
    $b64 = -join @($lines | Where-Object { $_.StartsWith($prefix) } | ForEach-Object { $_.Substring($prefix.Length) })
    if (-not $b64) { throw "no data for $k" }
    if ((Get-Sha256 ([Convert]::FromBase64String($b64))) -ne $sha) { throw "checksum of $k" }
  }
  if ($ids.Count -ne 1) { throw "more than one package id" }
  if ($vers.Count -ne 1) { throw "more than one version" }
  $id = @($ids.Keys)[0]
  if ($pkgOwner -eq $Owner) { if ($id.Contains("/")) { throw "own package must use the short id, not $id" } ; $name = $id }
  else { if ($id -notlike "$pkgOwner/*") { throw "id $id is outside the namespace $pkgOwner/" } ; $name = $id.Split("/")[1] }
  if ($name -in @("pm", "help", "nk", "nkcmd")) { throw "reserved name $name" }
  return @{ id = $id; name = $name; version = @($vers.Keys)[0]; lines = $lines }
}

$rows = New-Object Collections.Generic.List[string]
$fullLines = New-Object Collections.Generic.List[string]
$seen = @{}; $bad = 0
foreach ($e in (Find-Packages)) {
  $label = "$($e.owner)/$($e.repo)"
  try {
    $bytes = Get-Bytes $e.url
    $p = Test-Package $bytes $e.owner
    $fullName = "$($e.owner)/$($p.name)"
    if ($seen.ContainsKey($fullName)) { throw "$fullName is already published by $($seen[$fullName])" }
    $seen[$fullName] = $label
    $rows.Add(("{0} {1} {2} {3} {4}" -f $fullName, $p.version, (Get-Sha256 $bytes), $e.url, (Get-Clean $e.description)))
    if ($e.owner -eq $Owner) { foreach ($l in $p.lines) { $fullLines.Add($l) } }
    Write-Host "ok   $label -> $fullName $($p.version)"
  } catch {
    $bad++
    Write-Warning "skip $label : $($_.Exception.Message)"
  }
}
$sorted = @($rows | Sort-Object)
$coreBytes = [IO.File]::ReadAllBytes((Resolve-Path $Core))
$head = [Text.Encoding]::ASCII.GetString($coreBytes, 0, [Math]::Min(400, $coreBytes.Length))
if ($head -notmatch 'nkcmd (?<v>\d+\.\d+\.\d+), ABI (?<a>\d+)') { throw "no version line in $Core" }
$coreLine = "nkcmd {0} {1} {2}" -f $Matches.v, (Get-Sha256 $coreBytes), $CoreUrl
$all = @("# nkcmd package index. Fields: name version sha256 url description", $coreLine) + $sorted
[IO.File]::WriteAllText($Out, (($all -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
Write-Host "index: $($sorted.Count) packages, $bad skipped -> $Out"

if ($Full) {
  $coreText = [Text.Encoding]::ASCII.GetString($coreBytes)
  $coreText = (($coreText -split "`r`n") | Where-Object { -not ($_.StartsWith(":nkcmd-idx:") -or $_.StartsWith(":nkcmd:")) }) -join "`r`n"
  if (-not $coreText.EndsWith("`r`n")) { $coreText += "`r`n" }
  $idx = @($fullLines | Where-Object { $_.StartsWith(":nkcmd-idx:") })
  $dat = @($fullLines | Where-Object { $_.StartsWith(":nkcmd:") })
  $body = if ($idx.Count) { (($idx + $dat) -join "`r`n") + "`r`n" } else { "" }
  [IO.File]::WriteAllText($Full, $coreText + $body, [Text.Encoding]::ASCII)
  Write-Host "full: $Full"
}
