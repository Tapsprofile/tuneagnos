#!/usr/bin/env pwsh
<#
DevOps on Steroids POC: Xonotic on Agones + Kubernetes (Minikube on Windows)

What this does:
- Verifies: minikube, kubectl, helm, Docker Desktop availability
- Starts Minikube with docker driver + UDP port mapping 7000-7100
- Installs Agones via Helm (gameserver port range 7000-7100)
- Waits for Agones pods to be Running/Ready

Run (PowerShell as Administrator):
  pwsh -ExecutionPolicy Bypass -File .\setup.ps1
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Write-Info([string]$Message) { Write-Host "[INFO ] $Message" -ForegroundColor Cyan }
function Write-Warn([string]$Message) { Write-Host "[WARN ] $Message" -ForegroundColor Yellow }
function Write-Err([string]$Message)  { Write-Host "[ERROR] $Message" -ForegroundColor Red }

function Assert-CommandExists {
  param(
    [Parameter(Mandatory)] [string] $Name,
    [Parameter(Mandatory)] [string] $InstallHint
  )
  $cmd = Get-Command $Name -ErrorAction SilentlyContinue
  if (-not $cmd) {
    throw "Missing required command '$Name'. Install it first. Hint: $InstallHint"
  }
  Write-Info "Found '$Name' at: $($cmd.Source)"
}

function Assert-DockerDesktopHealthy {
  # We can’t perfectly detect “Docker Desktop” vs “Docker Engine”, so we verify Docker CLI + daemon reachability.
  Assert-CommandExists -Name 'docker' -InstallHint 'Install Docker Desktop for Windows and ensure it is running.'
  try {
    $null = docker info --format '{{json .}}' 2>$null
  } catch {
    throw "Docker daemon not reachable. Start Docker Desktop and wait until it finishes initializing, then re-run."
  }
  Write-Info "Docker daemon is reachable."
}

function Invoke-External {
  param(
    [Parameter(Mandatory)] [string] $FilePath,
    [Parameter(Mandatory)] [string[]] $Arguments
  )
  $cmdLine = ($Arguments | ForEach-Object { if ($_ -match '\s') { '"{0}"' -f $_ } else { $_ } }) -join ' '
  Write-Info "Running: $FilePath $cmdLine"
  & $FilePath @Arguments
  if ($LASTEXITCODE -ne 0) {
    throw "Command failed with exit code $LASTEXITCODE: $FilePath $cmdLine"
  }
}

function Wait-ForAgonesPods {
  param(
    [int] $TimeoutSeconds = 300
  )

  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  $ns = 'agones-system'

  Write-Info "Waiting for Agones pods in namespace '$ns' to become Running/Ready (timeout: ${TimeoutSeconds}s)..."
  while ((Get-Date) -lt $deadline) {
    $json = & kubectl get pods -n $ns -o json 2>$null
    if (-not $json) {
      Start-Sleep -Seconds 2
      continue
    }

    $pods = ($json | ConvertFrom-Json).items
    if (-not $pods -or $pods.Count -eq 0) {
      Start-Sleep -Seconds 2
      continue
    }

    $notReady = @()
    foreach ($p in $pods) {
      $phase = $p.status.phase
      $name = $p.metadata.name

      if ($phase -eq 'Succeeded') { continue } # jobs/hooks may succeed
      if ($phase -ne 'Running') { $notReady += "$name ($phase)"; continue }

      $conds = @($p.status.conditions | Where-Object { $_.type -eq 'Ready' })
      $isReady = ($conds.Count -gt 0 -and $conds[0].status -eq 'True')
      if (-not $isReady) { $notReady += "$name (NotReady)"; continue }
    }

    if ($notReady.Count -eq 0) {
      Write-Info "Agones pods are Running and Ready."
      return
    }

    Write-Info ("Still waiting on: " + ($notReady -join ', '))
    Start-Sleep -Seconds 4
  }

  Write-Warn "Timed out waiting for Agones pods. Dumping current state for debugging:"
  & kubectl get pods -n agones-system -o wide
  throw "Agones did not become ready within ${TimeoutSeconds}s."
}

try {
  if ($IsWindows) {
    try {
      $isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
      )
      if (-not $isAdmin) {
        Write-Warn "Not running as Administrator. This may cause networking/port binding issues. Re-run PowerShell as Administrator if you hit errors."
      }
    } catch {
      # Non-fatal; continue.
    }
  }

  Write-Info "Validating prerequisites..."
  Assert-CommandExists -Name 'minikube' -InstallHint 'Install Minikube: https://minikube.sigs.k8s.io/docs/start/'
  Assert-CommandExists -Name 'kubectl'  -InstallHint 'Install kubectl: https://kubernetes.io/docs/tasks/tools/'
  Assert-CommandExists -Name 'helm'     -InstallHint 'Install Helm: https://helm.sh/docs/intro/install/'
  Assert-DockerDesktopHealthy

  Write-Info "Starting Minikube (docker driver) with gaming-optimized resources + UDP port mapping 7000-7100..."
  # Required by the prompt; some older Minikube versions may not support --ports on start.
  Invoke-External -FilePath 'minikube' -Arguments @(
    'start',
    '--cpus=3',
    '--memory=4000mb',
    '--driver=docker',
    '--ports=7000-7100:7000-7100/udp'
  )

  Write-Info "Pointing kubectl at Minikube context..."
  Invoke-External -FilePath 'kubectl' -Arguments @('config', 'use-context', 'minikube')

  Write-Info "Installing Agones via Helm (port range 7000-7100)..."
  # Add Agones Helm repo if missing; update either way.
  $hasAgonesRepo = $false
  try {
    $repos = & helm repo list -o json | ConvertFrom-Json
    foreach ($r in $repos) {
      if ($r.name -eq 'agones') { $hasAgonesRepo = $true; break }
    }
  } catch {
    # Helm without JSON output support (rare). Fallback to text parse.
    $text = & helm repo list 2>$null
    if ($text -match '^\s*agones\s+' -or $text -match "`nagones`t") { $hasAgonesRepo = $true }
  }
  if (-not $hasAgonesRepo) {
    Invoke-External -FilePath 'helm' -Arguments @('repo', 'add', 'agones', 'https://agones.dev/chart/stable')
  }
  Invoke-External -FilePath 'helm' -Arguments @('repo', 'update')

  # Idempotent install/upgrade.
  Invoke-External -FilePath 'helm' -Arguments @(
    'upgrade', '--install', 'agones', 'agones/agones',
    '--namespace', 'agones-system',
    '--create-namespace',
    '--set', 'gameservers.minPort=7000',
    '--set', 'gameservers.maxPort=7100'
  )

  Wait-ForAgonesPods -TimeoutSeconds 300

  Write-Info "Setup complete."
  Write-Host ""
  Write-Info "Next steps:"
  Write-Host "  1) Deploy the Xonotic fleet:  kubectl apply -f .\fleet.yaml"
  Write-Host "  2) Watch servers:             kubectl get gs"
  Write-Host "  3) Connect from Xonotic:      127.0.0.1:<PORT-from-kubectl>"
  Write-Host ""
} catch {
  Write-Err $_.Exception.Message
  Write-Warn "If Minikube failed on '--ports', upgrade Minikube to a recent version and re-run."
  exit 1
}

