param(
    [switch]$Internet
)

# Run Go API + Flutter web from one terminal (repo root).
# Usage:  .\dev.ps1
#         .\dev.ps1 -Internet
#         .\dev.cmd

$ErrorActionPreference = "Stop"
$Root = $PSScriptRoot
$script:TunnelProcesses = @()

if (-not (Test-Path "$Root\backend\.env")) {
    Copy-Item "$Root\backend\.env.example" "$Root\backend\.env"
    Write-Host "Created backend/.env from .env.example" -ForegroundColor Yellow
}

function Stop-ListenerOnPort([int]$Port) {
    $conns = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    foreach ($c in $conns) {
        Write-Host "[api] Stopping process on port $Port (PID $($c.OwningProcess))..." -ForegroundColor Yellow
        Stop-Process -Id $c.OwningProcess -Force -ErrorAction SilentlyContinue
    }
}

function Stop-Backend {
    if ($script:BackendProcess -and -not $script:BackendProcess.HasExited) {
        Write-Host "`nStopping API (PID $($script:BackendProcess.Id))..." -ForegroundColor Cyan
        Stop-Process -Id $script:BackendProcess.Id -Force -ErrorAction SilentlyContinue
    }
    Stop-ListenerOnPort 8081
}

function Stop-Tunnels {
    foreach ($p in $script:TunnelProcesses) {
        if ($p -and -not $p.HasExited) {
            Write-Host "Stopping tunnel (PID $($p.Id))..." -ForegroundColor Cyan
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
        }
    }
}

function Wait-Health([string]$Url, [string]$Name) {
    for ($i = 0; $i -lt 30; $i++) {
        if ($script:BackendProcess -and $script:BackendProcess.HasExited) {
            throw "Backend exited during startup. See errors above (often port 8081 is still in use)."
        }
        try {
            $null = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 2
            return
        } catch {
            Start-Sleep -Seconds 1
        }
    }
    throw "$Name did not respond at $Url within 30s."
}

function Wait-TunnelUrl([string]$Name, [string[]]$LogPaths, [System.Diagnostics.Process]$Process) {
    for ($i = 0; $i -lt 60; $i++) {
        if ($Process.HasExited) {
            throw "$Name tunnel exited before giving a public URL. Check $($LogPaths -join ', ')."
        }
        foreach ($path in $LogPaths) {
            if (Test-Path $path) {
                $text = Get-Content -Path $path -Raw -ErrorAction SilentlyContinue
                if ([string]::IsNullOrWhiteSpace($text)) {
                    continue
                }
                $match = [regex]::Match($text, 'https://[a-zA-Z0-9-]+\.trycloudflare\.com')
                if ($match.Success) {
                    return $match.Value
                }
            }
        }
        Start-Sleep -Seconds 1
    }
    throw "Timed out waiting for $Name tunnel URL."
}

function Start-CloudflareTunnel([string]$Name, [int]$Port) {
    $cloudflared = Join-Path $Root "tools\cloudflared.exe"
    if (-not (Test-Path $cloudflared)) {
        throw "Missing $cloudflared. Download cloudflared.exe into tools first."
    }

    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $outLog = Join-Path $Root "cloudflared-$Name-$stamp.out.log"
    $errLog = Join-Path $Root "cloudflared-$Name-$stamp.err.log"
    Write-Host "[$Name] Starting public tunnel for localhost:$Port..." -ForegroundColor Cyan
    $proc = Start-Process -FilePath $cloudflared `
        -ArgumentList @("tunnel", "--url", "http://localhost:$Port") `
        -WorkingDirectory $Root `
        -RedirectStandardOutput $outLog `
        -RedirectStandardError $errLog `
        -WindowStyle Hidden `
        -PassThru
    $script:TunnelProcesses += $proc

    $url = Wait-TunnelUrl $Name @($outLog, $errLog) $proc
    Write-Host "[$Name] Public URL: $url" -ForegroundColor Green
    return $url
}

try {
    Write-Host "=== Sapience full stack ===" -ForegroundColor Green
    if ($Internet) {
        Write-Host "Mode:      internet tunnels" -ForegroundColor DarkGray
    } else {
        Write-Host "Mode:      local" -ForegroundColor DarkGray
    }

    Stop-ListenerOnPort 8081
    Start-Sleep -Seconds 1

    $apiBaseUrl = "http://localhost:8081"
    $dashboardUrl = "http://localhost:8080"
    if ($Internet) {
        $apiBaseUrl = Start-CloudflareTunnel "api" 8081
        $dashboardUrl = "$apiBaseUrl/dashboard/"

        $env:PUBLIC_BASE_URL = $apiBaseUrl
        $env:CORS_ORIGINS = "*"
        $env:STUN_SERVERS = "stun:stun.l.google.com:19302,stun:openrelay.metered.ca:80"
        $env:TURN_SERVERS = "turn:openrelay.metered.ca:80,turn:openrelay.metered.ca:80?transport=tcp,turn:openrelay.metered.ca:443,turns:openrelay.metered.ca:443?transport=tcp"
        $env:TURN_SERVER = ""
        $env:TURN_USERNAME = "openrelayproject"
        $env:TURN_PASSWORD = "openrelayproject"

        Write-Host "[web] Building Flutter dashboard for internet mode..." -ForegroundColor Cyan
        Push-Location "$Root\copilot_app_frontend"
        flutter pub get | Out-Null
        $flutterApiUrl = "$apiBaseUrl/api"
        flutter build web --release `
            --base-href=/dashboard/ `
            --dart-define=API_URL=$flutterApiUrl `
            --dart-define=ENV=development `
            --dart-define=ENABLE_LOGGING=true `
            --output "$Root\backend\dashboard"
        Pop-Location
    }

    Write-Host "API:       $apiBaseUrl/api" -ForegroundColor DarkGray
    Write-Host "Dashboard: $dashboardUrl" -ForegroundColor DarkGray

    Write-Host "[api] Starting Go backend on :8081..." -ForegroundColor Cyan
    $script:BackendProcess = Start-Process -FilePath "go" `
        -ArgumentList "run", "." `
        -WorkingDirectory "$Root\backend" `
        -PassThru `
        -NoNewWindow

    Wait-Health "http://localhost:8081/health" "Backend"
    Write-Host "[api] Ready" -ForegroundColor Green

    if ($Internet) {
        $encodedApi = [System.Uri]::EscapeDataString($apiBaseUrl)
        Write-Host ""
        Write-Host "Open dashboard: $dashboardUrl" -ForegroundColor Green
        Write-Host "Phone sender:   $apiBaseUrl/static/stream-sender.html?vehicle=2&api=$encodedApi" -ForegroundColor Green
        Write-Host "Viewer test:    $apiBaseUrl/static/stream-viewer.html?room=vehicle-2&api=$encodedApi" -ForegroundColor Green
        Write-Host ""
    }

    if ($Internet) {
        Write-Host "Internet mode is ready. Keep this terminal open." -ForegroundColor Green
        while ($true) {
            if ($script:BackendProcess.HasExited) {
                throw "Backend stopped."
            }
            Start-Sleep -Seconds 5
        }
    }

    Write-Host "[web] Starting Flutter (Chrome :8080)...`n" -ForegroundColor Cyan
    Push-Location "$Root\copilot_app_frontend"
    flutter pub get | Out-Null

    $flutterApiUrl = "$apiBaseUrl/api"
    flutter run -d chrome --web-port=8080 `
        --dart-define=API_URL=$flutterApiUrl `
        --dart-define=ENV=development `
        --dart-define=ENABLE_LOGGING=true
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
    Stop-Backend
    Stop-Tunnels
}
