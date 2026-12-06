<#
    download-fast.ps1  -  multi-threaded (HTTP Range) downloader for JiYuKiller packages
    Usage:
        powershell -ExecutionPolicy Bypass -File .\download-fast.ps1 -Name JiYuKiller-3.0.0-beta.1-setup-x64.exe
        powershell -ExecutionPolicy Bypass -File .\download-fast.ps1 -Url <url> [-OutFile file.exe] [-Threads 8]
    Behaviour:
        - Splits the file into <Threads> byte ranges, downloads them in parallel (HttpWebRequest + AddRange,
          because Invoke-WebRequest refuses a user-supplied Range header on PowerShell 5.1).
        - Verifies every part length and retries a broken part once.
        - Falls back to a single-stream download when Range is unsupported.
        - Verifies SHA256 against SHA256SUMS.txt when that file sits next to -OutFile.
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
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
[System.Net.ServicePointManager]::DefaultConnectionLimit = 64

if (-not $Url) {
    if (-not $Name) { $Name = "JiYuKiller-3.0.0-beta.1-setup-x64.exe" }
    $Url = $BaseUrl.TrimEnd("/") + "/" + $Name
}
if (-not $OutFile) { $OutFile = ($Url.Split("?")[0] -split "/")[-1] }
$OutFile = [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $OutFile))

Write-Host "== JiYuKiller fast downloader ==" -ForegroundColor Cyan
Write-Host "URL      : $Url"
Write-Host "Save to  : $OutFile"
Write-Host "Threads  : $Threads"
Write-Host ""

# ---------- 1. probe size + range support ----------
$len = 0L
$useRanges = $false
try {
    $head = Invoke-WebRequest -Uri $Url -Method Head -UseBasicParsing -TimeoutSec 30
    $len = [int64]$head.Headers["Content-Length"]
    $useRanges = ($head.Headers["Accept-Ranges"] -eq "bytes")
} catch {
    Write-Host ("[i] HEAD failed: " + $_.Exception.Message) -ForegroundColor Yellow
}

if ($len -le 0 -or -not $useRanges) {
    if ($len -le 0) {
        Write-Host "[!] Unknown size, single stream download." -ForegroundColor Yellow
    } else {
        Write-Host "[i] Server does not advertise Range support, single stream download." -ForegroundColor Yellow
    }
    Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing -TimeoutSec 900
} else {
    $chunk = [int64][math]::Ceiling($len / $Threads)
    if ($chunk -lt 65536) { $chunk = 65536 }

    $spec = New-Object System.Collections.ArrayList
    $i = 0
    while ($true) {
        $start = [int64]($i * $chunk)
        if ($start -ge $len) { break }
        $end = [int64][math]::Min($start + $chunk - 1, $len - 1)
        [void]$spec.Add([pscustomobject]@{ Index = $i; Start = $start; End = $end; Expect = ($end - $start + 1) })
        $i++
    }
    Write-Host ("[i] size {0:N0} bytes -> {1} parts, {2:N0} bytes/part" -f $len, $spec.Count, $chunk)

    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("jyk-dl-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
    $sw = [System.Diagnostics.Stopwatch]::StartNew()

    $jobBody = {
        param($u, $s, $e, $f)
        $ProgressPreference = "SilentlyContinue"
        $ErrorActionPreference = "Stop"
        [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12
        [System.Net.ServicePointManager]::DefaultConnectionLimit = 64
        $req = [System.Net.HttpWebRequest]::Create($u)
        $req.Timeout = 600000
        $req.ReadWriteTimeout = 600000
        $req.UserAgent = "JiYuKiller-downloader/1.0"
        $req.AddRange([int64]$s, [int64]$e)
        $resp = $req.GetResponse()
        try {
            $in = $resp.GetResponseStream()
            $out = [System.IO.File]::Create($f)
            try { $in.CopyTo($out) } finally { $out.Dispose(); $in.Dispose() }
        } finally { $resp.Close() }
        (Get-Item $f).Length
    }

    # ---------- 2. parallel download ----------
    $jobs = @()
    foreach ($p in $spec) {
        $null = $jobs += Start-Job -ScriptBlock $jobBody -ArgumentList $Url, $p.Start, $p.End, (Join-Path $tmpDir ("part" + $p.Index + ".bin"))
    }

    $lastPct = -1
    while ($true) {
        $finished = @($jobs | Where-Object { $_.State -ne "Running" -and $_.State -ne "NotStarted" })
        $bytes = 0L
        foreach ($p in $spec) {
            $f = Join-Path $tmpDir ("part" + $p.Index + ".bin")
            if (Test-Path $f) { $bytes += (Get-Item $f).Length }
        }
        $pct = if ($len -gt 0) { [math]::Min(100, [math]::Round(($bytes / $len) * 100)) } else { 0 }
        if ($pct -ne $lastPct -or $finished.Count -eq $jobs.Count) {
            $spd = if ($sw.Elapsed.TotalSeconds -gt 0) { $bytes / 1MB / $sw.Elapsed.TotalSeconds } else { 0 }
            Write-Progress -Activity ("Downloading " + (Split-Path -Leaf $OutFile)) `
                -Status ("{0}%  {1:N2} MB  {2:N2} MB/s  ({3}/{4} parts)" -f $pct, ($bytes / 1MB), $spd, $finished.Count, $jobs.Count) `
                -PercentComplete ([math]::Max(0, $pct))
            $lastPct = $pct
        }
        if ($finished.Count -eq $jobs.Count) { break }
        Start-Sleep -Milliseconds 200
    }
    Write-Progress -Activity "Downloading" -Completed

    foreach ($j in $jobs) {
        $err = Receive-Job -Job $j -ErrorAction SilentlyContinue -ErrorVariable jobErr
        if ($jobErr) { Write-Host ("[i] part job error: " + ($jobErr[0].ToString())) -ForegroundColor DarkYellow }
        Remove-Job -Job $j -Force -ErrorAction SilentlyContinue
    }

    # ---------- 3. verify parts, retry broken ones once ----------
    foreach ($p in $spec) {
        $f = Join-Path $tmpDir ("part" + $p.Index + ".bin")
        $ok = (Test-Path $f) -and ((Get-Item $f).Length -eq $p.Expect)
        if (-not $ok) {
            Write-Host ("[i] retry part {0} ({1:N0} bytes)" -f $p.Index, $p.Expect) -ForegroundColor Yellow
            $req = [System.Net.HttpWebRequest]::Create($Url)
            $req.Timeout = 600000
            $req.ReadWriteTimeout = 600000
            $req.UserAgent = "JiYuKiller-downloader/1.0"
            $req.AddRange([int64]$p.Start, [int64]$p.End)
            $resp = $req.GetResponse()
            try {
                $in = $resp.GetResponseStream()
                $out = [System.IO.File]::Create($f)
                try { $in.CopyTo($out) } finally { $out.Dispose(); $in.Dispose() }
            } finally { $resp.Close() }
            if ((Get-Item $f).Length -ne $p.Expect) { throw ("part {0} still broken" -f $p.Index) }
        }
    }

    # ---------- 4. merge ----------
    $fs = [System.IO.File]::Create($OutFile)
    try {
        foreach ($p in ($spec | Sort-Object Index)) {
            $in = [System.IO.File]::OpenRead((Join-Path $tmpDir ("part" + $p.Index + ".bin")))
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

# ---------- 5. hash verify ----------
$hash = (Get-FileHash -Path $OutFile -Algorithm SHA256).Hash.ToLower()
Write-Host "SHA256   : $hash"
$sums = Join-Path (Split-Path -Parent $OutFile) "SHA256SUMS.txt"
if (Test-Path $sums) {
    $line = Select-String -Path $sums -Pattern (Split-Path -Leaf $OutFile) -SimpleMatch | Select-Object -First 1
    if ($line) {
        $expect = ($line.Line -split "\s+")[0].ToLower()
        if ($expect -eq $hash) {
            Write-Host "[OK] SHA256 verified against SHA256SUMS.txt" -ForegroundColor Green
        } else {
            Write-Host "[X] SHA256 MISMATCH - do not run this file" -ForegroundColor Red
            exit 2
        }
    }
} else {
    Write-Host "[i] SHA256SUMS.txt not found next to the target file; compare the hash manually." -ForegroundColor Yellow
}
Write-Host ("Saved to " + $OutFile) -ForegroundColor Cyan
