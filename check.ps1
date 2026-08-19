# Monitoring health check (PowerShell)
# Run: cd monitoring; .\check.ps1

$grafanaPort = if ($env:GRAFANA_PORT) { $env:GRAFANA_PORT } else { "13030" }

Write-Host "=== Docker containers ===" -ForegroundColor Cyan
docker ps --filter "name=monitoring" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

Write-Host ""
Write-Host "=== Grafana (port $grafanaPort) ===" -ForegroundColor Cyan
try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:$grafanaPort/login" -UseBasicParsing -TimeoutSec 5
    Write-Host "OK HTTP $($r.StatusCode) - Grafana responds locally" -ForegroundColor Green
} catch {
    Write-Host "FAIL - Grafana not responding on 127.0.0.1:${grafanaPort}" -ForegroundColor Red
    Write-Host $_.Exception.Message
}

Write-Host ""
Write-Host "=== Prometheus ===" -ForegroundColor Cyan
try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:9090/-/ready" -UseBasicParsing -TimeoutSec 5
    Write-Host "OK HTTP $($r.StatusCode)" -ForegroundColor Green
} catch {
    Write-Host "FAIL - $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "=== Spring Boot actuator ===" -ForegroundColor Cyan
foreach ($p in @(8080, 8081, 8082, 8083)) {
    try {
        Invoke-WebRequest -Uri "http://127.0.0.1:$p/actuator/health" -UseBasicParsing -TimeoutSec 3 | Out-Null
        Write-Host "  :$p OK" -ForegroundColor Green
    } catch {
        Write-Host "  :$p DOWN" -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "=== Browser URLs ===" -ForegroundColor Cyan
Write-Host "On this machine: http://127.0.0.1:$grafanaPort (admin / admin)"
Write-Host "From another PC use server IP, not localhost:"
Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike "127.*" } |
    Select-Object -ExpandProperty IPAddress -First 5 |
    ForEach-Object { Write-Host "  http://$_`:$grafanaPort" }
Write-Host ""
Write-Host "Prometheus targets: http://127.0.0.1:9090/targets"
Write-Host "If remote access fails, open port $grafanaPort in firewall." -ForegroundColor Yellow
