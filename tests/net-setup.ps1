# Prepares a fake publication for tests\test-net.cmd: package files, a newer core and index.txt, all under file:// URLs.
#   -Stage 1: hello 1.0.0, someone/hello 2.0.0, a rejected package; core = the tested version
#   -Stage 2: hello 1.1.0; core = the tested version with 0.3.0 -> 0.3.1
#   -Stage 3: stage 2 plus hand-written lines the index builder would refuse (bad checksum, wrong id)
param([string]$T, [string]$N, [int]$Stage)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$pub = Join-Path $T "pub"
$U = "file:///" + ($pub -replace '\\', '/')
if (-not (Test-Path $pub)) {
  New-Item -ItemType Directory $pub | Out-Null
  $fx = Join-Path $PSScriptRoot "fixtures\hello.js.bat"
  foreach ($p in @(@("hello", "1.0.0", "hello-1.0.0"), @("hello", "1.1.0", "hello-1.1.0"), @("someone/hello", "2.0.0", "someone-hello"))) {
    $out = & $N pm pack $fx $p[0] $p[1] js
    [IO.File]::WriteAllText((Join-Path $pub "$($p[2]).nkpkg"), (($out -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  }
  $core = [IO.File]::ReadAllText($N)
  $new = $core -replace 'nkcmd 0\.3\.0, ABI', 'nkcmd 0.3.1, ABI' -replace '\.nk\.ver=0\.3\.0', '.nk.ver=0.3.1'
  [IO.File]::WriteAllText((Join-Path $pub "core-new.cmd"), $new, [Text.Encoding]::ASCII)
  Copy-Item $N (Join-Path $pub "core-same.cmd")
}
$hello = if ($Stage -eq 1) { "hello-1.0.0" } else { "hello-1.1.0" }
$coreFile = if ($Stage -eq 1) { "core-same.cmd" } else { "core-new.cmd" }
$entries = @(
  @{ owner = "slnknrr-dev"; repo = "helloapi-lib"; description = "test package & demo"; url = "$U/$hello.nkpkg" },
  @{ owner = "someone"; repo = "hello"; description = "other hello"; url = "$U/someone-hello.nkpkg" },
  @{ owner = "evil"; repo = "x"; description = "claims the short id hello"; url = "$U/hello-1.0.0.nkpkg" }
)
$ej = Join-Path $T "entries.json"
($entries | ConvertTo-Json) | Set-Content $ej -Encoding ASCII
$ix = Join-Path $T "index.txt"
& (Join-Path $root "tools\build-index.ps1") -Entries $ej -Out $ix -Core (Join-Path $pub $coreFile) -CoreUrl "$U/$coreFile" -Full (Join-Path $T "full.cmd") *>&1 | Out-File -Encoding ascii (Join-Path $T "build-index.log")
if ($Stage -eq 3) {
  $sha = (Get-FileHash (Join-Path $pub "hello-1.0.0.nkpkg") -Algorithm SHA256).Hash.ToLower()
  $extra = @("slnknrr-dev/bad 1.0.0 $('0' * 64) $U/hello-1.0.0.nkpkg wrong checksum", "evil/y 1.0.0 $sha $U/hello-1.0.0.nkpkg wrong id")
  [IO.File]::AppendAllText($ix, (($extra -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
}
