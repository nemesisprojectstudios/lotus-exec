# Lotus Nano - PowerShell one-liner to run without downloading
# Usage: iwr https://raw.githubusercontent.com/nemesisprojectstudios/lotus-exec/main/run-nano.ps1 -UseBasicParsing | iex
#
# Downloads the latest Lotus.Nano.exe from this repository's releases and runs
# it in this console. The executable is self-contained (no .NET install needed).

$ErrorActionPreference = 'Stop'
# The default progress bar makes a ~35 MB Invoke-WebRequest download look hung.
$ProgressPreference = 'SilentlyContinue'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
    # Older policy state - TLS 1.2 is already the default on Win10 1809+.
}

$repo = "nemesisprojectstudios/lotus-exec"
$assetName = "Lotus.Nano.exe"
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
            Write-Host "Existing Lotus.Nano copy is still running - starting that one (close it and re-run for the latest build)." -ForegroundColor Yellow
        }
    }

    if ($canDownload) {
        Write-Host "Downloading Lotus.Nano from GitHub releases..." -ForegroundColor Cyan
        Invoke-WebRequest -Uri $downloadUrl -OutFile $tempPath -UseBasicParsing

        $file = Get-Item -LiteralPath $tempPath
        if ($file.Length -lt 1MB) {
            throw "Downloaded file is only $($file.Length) bytes - a proxy or blocker returned an error page instead of the executable."
        }

        # The download carries a Mark-of-the-Web and the exe is unsigned; remove
        # the flag so SmartScreen does not block the first launch.
        Unblock-File -LiteralPath $tempPath
        Write-Host "Download complete. Running Lotus.Nano..." -ForegroundColor Green
    }

    # Nano is a console/TUI app: run it in this console so its output is visible
    # and the exit code propagates. (PowerShell waits for console apps.)
    & $tempPath @args
    exit $LASTEXITCODE
} catch {
    Write-Error "Failed to download or run Lotus.Nano: $_"
    exit 1
}
