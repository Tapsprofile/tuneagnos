#!/usr/bin/env pwsh
<#
DevOps on Steroids POC: Xonotic on Agones (Minikube + Docker Desktop)

- Verifies prerequisites: minikube, kubectl, helm, Docker Desktop (docker engine reachable)
- Starts Minikube using docker driver with UDP port mapping 7000-7100
- Installs/updates Agones via Helm with gameserver port range 7000-7100
- Waits for Agones controller pods to be Ready/Running
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Assert-Command {
  param(
    [Parameter(Mandatory)]
    [string]$Name
  )

  $cmd = Get-Command $Name -ErrorAction SilentlyContinue
  if (-not $cmd) {
    throw "Missing prerequisite: '$Name' was not found in PATH. Install it and re-run."
  }
}

function Assert-DockerEngine {
  Assert-Command -Name 'docker'
  try {
    # If Docker Desktop isn't running, this will fail fast.
    docker info *> $null
  } catch {
    throw "Docker engine is not reachable. Ensure Docker Desktop is installed AND running, then re-run. Details: $($_.Exception.Message)"
  }
}

function Invoke-External {
  param(
    [Parameter(Mandatory)]
    [string]$Exe,
    [Parameter()]
    [string[]]$Args = @()
  )

  Write-Host ">> $Exe $($Args -join ' ')" -ForegroundColor Cyan
  $p = Start-Process -FilePath $Exe -ArgumentList $Args -NoNewWindow -PassThru -Wait
  if ($p.ExitCode -ne 0) {
    throw "Command failed (exit $($p.ExitCode)): $Exe $($Args -join ' ')"
  }
}

function Wait-AgonesController {
  param(
    [int]$TimeoutSeconds = 300
  )

  $ns = 'agones-system'

  Write-Host "Waiting for Agones controller pods in namespace '$ns'..." -ForegroundColor Yellow

  # Prefer readiness gates (stronger than just "Running").
  try {
    Invoke-External -Exe 'kubectl' -Args @('wait', '--for=condition=Ready', 'pods', '--all', '-n', $ns, "--timeout=${TimeoutSeconds}s")
    return
  } catch {
    # Fall back to a phase poll if kubectl wait is unavailable for any reason.
    Write-Host "kubectl wait did not succeed, falling back to polling pod phases..." -ForegroundColor DarkYellow
  }

  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  while ((Get-Date) -lt $deadline) {
    try {
      $pods = kubectl get pods -n $ns -o json | ConvertFrom-Json
      if (-not $pods.items -or $pods.items.Count -eq 0) {
        Start-Sleep -Seconds 3
        continue
      }

      $notRunning = @($pods.items | Where-Object { $_.status.phase -ne 'Running' })
      if ($notRunning.Count -eq 0) {
        Write-Host "Agones pods are Running." -ForegroundColor Green
        return
      }
    } catch {
      # transient
    }
    Start-Sleep -Seconds 3
  }

  throw "Timed out waiting for Agones controller pods after ${TimeoutSeconds}s."
}

try {
  Write-Host "Validating prerequisites..." -ForegroundColor Yellow
  Assert-Command -Name 'minikube'
  Assert-Command -Name 'kubectl'
  Assert-Command -Name 'helm'
  Assert-DockerEngine

  Write-Host "Starting Minikube (docker driver, UDP ports 7000-7100)..." -ForegroundColor Yellow
  Invoke-External -Exe 'minikube' -Args @(
    'start',
    '--cpus=3',
    '--memory=4000mb',
    '--driver=docker',
    '--ports=7000-7100:7000-7100/udp'
  )

  Write-Host "Configuring Helm repo for Agones..." -ForegroundColor Yellow
  Invoke-External -Exe 'helm' -Args @('repo', 'add', 'agones', 'https://agones.dev/chart/stable')
  Invoke-External -Exe 'helm' -Args @('repo', 'update')

  Write-Host "Installing/Upgrading Agones (gameserver ports 7000-7100)..." -ForegroundColor Yellow
  Invoke-External -Exe 'helm' -Args @(
    'upgrade', '--install', 'agones', 'agones/agones',
    '--namespace', 'agones-system',
    '--create-namespace',
    '--set', 'gameservers.minPort=7000',
    '--set', 'gameservers.maxPort=7100'
  )

  Wait-AgonesController -TimeoutSeconds 300

  Write-Host ""
  Write-Host "Agones is installed and ready." -ForegroundColor Green
  Write-Host "Next: kubectl apply -f .\fleet.yaml" -ForegroundColor Green
} catch {
  Write-Error $_
  exit 1
}

