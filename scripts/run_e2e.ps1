[CmdletBinding()]
param(
    [switch]$RunDevice,
    [string]$DeviceId,
    [string]$BackendUrl = "",
    [string]$IntegrationTest = "integration_test/app_smoke_test.dart"
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$backendRoot = Join-Path (Split-Path -Parent $root) 'primajasa_ticketing'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportRoot = Join-Path $root "reports\e2e-$stamp"
New-Item -ItemType Directory -Path $reportRoot -Force | Out-Null

function Invoke-Captured {
    param([string]$Name, [string]$Command, [string]$WorkingDirectory)
    $path = Join-Path $reportRoot "$Name.txt"
    Push-Location $WorkingDirectory
    try {
        & powershell -NoProfile -Command $Command *>&1 |
            Tee-Object -FilePath $path |
            Out-Host
        return $LASTEXITCODE
    } finally { Pop-Location }
}

$summary = [ordered]@{
    started_at = (Get-Date).ToString('o')
    device_requested = $RunDevice.IsPresent
    integration_test = $IntegrationTest
    statuses = [ordered]@{}
}

$summary.statuses.flutter_tests = Invoke-Captured 'flutter-test' 'flutter test --reporter expanded' $root
$summary.statuses.flutter_analyze = Invoke-Captured 'flutter-analyze' 'flutter analyze' $root

if (Test-Path -LiteralPath $backendRoot) {
    $summary.statuses.laravel_tests = Invoke-Captured 'laravel-test' 'php artisan test --testdox' $backendRoot
} else {
    $summary.statuses.laravel_tests = 'BLOCKED: backend repository not found'
}

if ($BackendUrl -ne '') {
    try {
        $response = Invoke-WebRequest -Uri $BackendUrl -Method Head -TimeoutSec 10 -UseBasicParsing
        $summary.statuses.backend_reachability = "PASS: HTTP $($response.StatusCode)"
    } catch {
        $summary.statuses.backend_reachability = "FAIL: $($_.Exception.Message)"
    }
} else {
    $summary.statuses.backend_reachability = 'SKIPPED: pass -BackendUrl to probe local backend'
}

if ($RunDevice) {
    if ($DeviceId -eq '') {
        $devices = (& flutter devices 2>&1 | Out-String)
        $devices | Set-Content (Join-Path $reportRoot 'flutter-devices.txt')
        $summary.statuses.device = 'BLOCKED: DeviceId required; see flutter-devices.txt'
    } else {
        $logcat = Get-Command adb -ErrorAction SilentlyContinue
        if ($null -eq $logcat) {
            $summary.statuses.device = 'BLOCKED: adb not available on PATH'
        } else {
            $logPath = Join-Path $reportRoot 'logcat.txt'
            $logProcess = Start-Process -FilePath $logcat.Source -ArgumentList @('-s', 'flutter:I', '*:S') -RedirectStandardOutput $logPath -PassThru
            try {
                $define = if ($BackendUrl -ne '') { " --dart-define=APP_BACKEND_URL=$BackendUrl" } else { '' }
                $command = "flutter test $IntegrationTest -d $DeviceId$define --reporter expanded"
                $summary.statuses.integration_test = Invoke-Captured 'integration-test' $command $root
            } finally {
                if (-not $logProcess.HasExited) { Stop-Process -Id $logProcess.Id -Force }
            }
        }
    }
} else {
    $summary.statuses.integration_test = 'SKIPPED: use -RunDevice only with approved test account and local backend'
}

$summary.finished_at = (Get-Date).ToString('o')
$summary | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $reportRoot 'summary.json')
$reportLines = @(
    '# Primajasa E2E Run'
    ''
    "Started: $($summary.started_at)"
    "Finished: $($summary.finished_at)"
    ''
    '## Status'
)
$reportLines += $summary.statuses.GetEnumerator() | ForEach-Object {
    "- $($_.Key): $($_.Value)"
}
$reportLines += ''
$reportLines += "Evidence: $reportRoot"
$reportLines | Set-Content (Join-Path $reportRoot 'REPORT.md')
Write-Output "Report: $reportRoot"
if (($summary.statuses.flutter_tests -is [int] -and $summary.statuses.flutter_tests -ne 0) -or ($summary.statuses.flutter_analyze -is [int] -and $summary.statuses.flutter_analyze -ne 0)) { exit 1 }
