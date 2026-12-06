<#
    download-fast.ps1  -  multi-threaded (Range parallel) downloader
    Usage:
        powershell -ExecutionPolicy Bypass -File .\download-fast.ps1 -Url <url> [-OutFile name.exe] [-Threads 8]
        powershell -ExecutionPolicy Bypass -File .\download-fast.ps1 -Name JiYuKiller-3.0.0-beta.1-setup-x64.exe
    Notes:
        - Falls back to a single-stream download when the server ignores Range requests.
        - Verifies SHA256 when a SHA256SUMS.txt sits next to -OutFile.
#>
[CmdletBinding()]
param(
    [string]$Url,
    [string]$Name,
    [string]$OutFile,
    [int]$Threads = 8,
    [string]$BaseUrl = "https://www.691376.xyz/assets/downloads/jyukiller/"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

if (-not $Url) {
    if (-not $Name) { $Name = "JiYuKiller-3.0.0-beta.1-setup-x64.exe" }
    $Url = $BaseUrl.TrimEnd("/") + "/" + $Name
}
if (-not $OutFile) {
    $OutFile = Split-Path -Leaf ($Url.Split("?")[0])
}
$OutFile = [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $OutFile))

Write-Host "== JiYuKiller fast downloader ==" -ForegroundColor Cyan
Write-Host "URL      : $Url"
Write-Host "Save to  : $OutFile"
Write-Host "Threads  : $Threads"
Write-Host ""

# ---------- 1. probe ----------
$head = $null
try {
    $head = Invoke-WebRequest -Uri $Url -Method Head -UseBasicParsing -TimeoutSec 30
} catch {
    Write-Host "[!] HEAD failed, try GET probe: $($_.Exception.Message)" -ForegroundColor Yellow
}
$len = 0L
$ranges = $false
if ($head) {
    $len = [int64]$head.Headers["Content-Length"]
    $ar = $head.Headers["Accept-Ranges"]
    $ranges = ($ar -eq "bytes")
}
if ($len -le 0) {
    Write-Host "[!] Unknown size, fallback to single stream." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
} elseif (-not $ranges) {
    Write-Host "[i] Server does not advertise Range support, single stream." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
} else {
    $chunk = [int64][math]::Ceiling($len / $Threads)
    if ($chunk -lt 65536) { $chunk = 65536 }
    $parts = @()
    for ($i = 0; $i -lt $Threads; $i++) {
        $start = [int64]($i * $chunk)
        if ($start -ge $len) { break }
        $end = [int64][math]::Min($start + $chunk - 1, $len - 1)
        $parts += , @{ Index = $i; Start = $start; End = $end }
    }

    Write-Host ("[i] size {0:N0} bytes -> {1} parts, {2:N0} bytes/part" -f $len, $parts.Count, $chunk)
    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("jyk-dl-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
    $sw = [System.Diagnostics.Stopwatch]::StartNew()

    $jobs = @()
    foreach ($p in $parts) {
        $idx = $p.Index
        $rng = "bytes=" + $p.Start + "-" + $p.End
        $file = Join-Path $tmpDir ("part" + $idx + ".bin")
        $jobs += Start-Job -ScriptBlock {
            param($u, $r, $f)
            $ProgressPreference = "SilentlyContinue"
            Invoke-WebRequest -Uri $u -Headers @{ Range = $r } -OutFile $f -UseBasicParsing -TimeoutSec 300
        } -ArgumentList $Url, $rng, $file
    }

    $done = 0
    while ($done -lt $parts.Count) {
        $done = ($jobs | Where-Object { $_.State -eq "Completed" }).Count
        $bytes = 0L
        foreach ($p in $parts) {
            $f = Join-Path $tmpDir ("part" + $p.Index + ".bin")
            if (Test-Path $f) { $bytes += (Get-Item $f).Length }
        }
        $pct = [math]::Round(($bytes / $len) * 100, 1)
        $spd = if ($sw.Elapsed.TotalSeconds -gt 0) { $bytes / 1024 / 1024 / $sw.Elapsed.TotalSeconds } else { 0 }
        Write-Progress -Activity "Downloading $([System.IO.Path]::GetFileName($OutFile))" `
            -Status ("{0}%  {1:N2} MB  {2:N2} MB/s  ({3}/{4} parts)" -f $pct, ($bytes / 1MB), $spd, $done, $parts.Count) `
            -PercentComplete $pct
        if ($done -lt $parts.Count) { Start-Sleep -Milliseconds 250 }
    }
    Write-Progress -Activity "Downloading" -Completed

    foreach ($j in $jobs) {
        $r = Receive-Job -Job $j -ErrorAction SilentlyContinue
        $j | Remove-Job -Force
    }

    # ---------- 2. merge ----------
    $fs = [System.IO.File]::Create($OutFile)
    try {
        foreach ($p in ($parts | Sort-Object Index)) {
            $f = Join-Path $tmpDir ("part" + $p.Index + ".bin")
            if (-not (Test-Path $f)) { throw "missing part: $idx" }
            $in = [System.IO.File]::OpenRead($f)
            try { $in.CopyTo($fs) } finally { $in.Dispose() }
        }
    } finally { $fs.Dispose() }
    Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue

    $total = (Get-Item $OutFile).Length
    if ($total -ne $len) {
        Write-Host ("[!] size mismatch: got {0:N0}, expected {1:N0}" -f $total, $len) -ForegroundColor Yellow
    } else {
        Write-Host ("[OK] merged {0:N0} bytes in {1:N1}s" -f $total, $sw.Elapsed.TotalSeconds) -ForegroundColor Green
    }
}

# ---------- 3. verify ----------
$hash = (Get-FileHash -Path $OutFile -Algorithm SHA256).Hash.ToLower()
Write-Host "SHA256   : $hash"
$sums = Join-Path ((Split-Path -Parent $OutFile)) "SHA256SUMS.txt"
if (Test-Path $sums) {
    $line = Select-String -Path $sums -Pattern ([System.IO.Path]::GetFileName($OutFile)) -SimpleMatch | Select-Object -First 1
    if ($line) {
        $expect = ($line.Line -split "\s+")[0].ToLower()
        if ($expect -eq $hash) {
            Write-Host "[OK] SHA256 verified against SHA256SUMS.txt" -ForegroundColor Green
        } else {
            Write-Host "[X] SHA256 MISMATCH, do not run this file" -ForegroundColor Red
            exit 2
        }
    }
} else {
    Write-Host "[i] SHA256SUMS.txt not found next to $([System.IO.Path]::GetFileName($OutFile)); compare manually." -ForegroundColor Yellow
}
Write-Host "Saved to $OutFile" -ForegroundColor Cyan
