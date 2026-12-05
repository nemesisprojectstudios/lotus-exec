# Lotus - PowerShell one-liner to run without downloading
# Usage: iwr https://raw.githubusercontent.com/nemesisprojectstudios/lotus-exec/main/run-lotus.ps1 -UseBasicParsing | iex
#
# Downloads the latest Lotus.exe from this repository's releases and starts it.
# The executable is self-contained (no .NET install required).

$ErrorActionPreference = 'Stop'
# The default progress bar makes a ~70 MB Invoke-WebRequest download look hung.
$ProgressPreference = 'SilentlyContinue'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
    # Older policy state - TLS 1.2 is already the default on Win10 1809+.
}

$repo = "nemesisprojectstudios/lotus-exec"
$assetName = "Lotus.exe"
$downloadUrl = "https://github.com/$repo/releases/latest/download/$assetName"
$cacheDir = Join-Path ([System.IO.Path]::GetTempPath()) "LotusRunner"
$tempPath = Join-Path $cacheDir $assetName
New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null

try {
    # A copy left by a previous run that is still running cannot be overwritten;
    # fall back to it instead of failing the whole one-liner.
    $canDownload = $true
    if (Test-Path -LiteralPath $tempPath) {
        try {
            $probe = [System.IO.File]::Open($tempPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
            $probe.Close()
        } catch {
            $canDownload = $false
            Write-Host "Existing Lotus copy is still running - starting that one (close it and re-run for the latest build)." -ForegroundColor Yellow
        }
    }

    if ($canDownload) {
        Write-Host "Downloading Lotus from GitHub releases..." -ForegroundColor Cyan
        Invoke-WebRequest -Uri $downloadUrl -OutFile $tempPath -UseBasicParsing

        $file = Get-Item -LiteralPath $tempPath
        if ($file.Length -lt 1MB) {
            throw "Downloaded file is only $($file.Length) bytes - a proxy or blocker returned an error page instead of the executable."
        }

        # The download carries a Mark-of-the-Web and the exe is unsigned; remove
        # the flag so SmartScreen does not block the first launch.
        Unblock-File -LiteralPath $tempPath
        Write-Host "Download complete. Running Lotus..." -ForegroundColor Green
    }

    # Start-Process returns immediately for the GUI app; & would work too, but
    # this way the one-liner finishes cleanly even while Lotus keeps running.
    # ArgumentList rejects a null/empty collection (always the case for
    # `iwr ... | iex`, where $args is null) - so only pass it when present.
    if ($null -ne $args -and $args.Count -gt 0) {
        Start-Process -FilePath $tempPath -ArgumentList $args
    } else {
        Start-Process -FilePath $tempPath
    }
} catch {
    Write-Error "Failed to download or run Lotus: $_"
    exit 1
}
