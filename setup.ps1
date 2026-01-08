Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Info {
  param([Parameter(Mandatory)][string]$Message)
  Write-Host "[INFO ] $Message"
}

function Write-Warn {
  param([Parameter(Mandatory)][string]$Message)
  Write-Host "[WARN ] $Message" -ForegroundColor Yellow
}

function Write-Err {
  param([Parameter(Mandatory)][string]$Message)
  Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Assert-Command {
  param(
    [Parameter(Mandatory)][string]$Name,
    [Parameter()][string]$Hint
  )
  if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
    $msg = "Required tool '$Name' not found in PATH."
    if ($Hint) { $msg = "$msg $Hint" }
    throw $msg
  }
}

function Invoke-External {
  param(
    [Parameter(Mandatory)][string]$Exe,
    [Parameter()][string[]]$Args = @()
  )
  Write-Info ("Running: {0} {1}" -f $Exe, ($Args -join ' '))
  & $Exe @Args
  if ($LASTEXITCODE -ne 0) {
    throw "Command failed (exit=$LASTEXITCODE): $Exe $($Args -join ' ')"
  }
}

function Assert-DockerDesktopRunning {
  Assert-Command -Name docker -Hint "Install Docker Desktop and ensure the 'docker' CLI is available."
  try {
    & docker info *> $null
    if ($LASTEXITCODE -ne 0) { throw "docker info returned non-zero exit code." }
  } catch {
    throw "Docker Desktop doesn't appear to be running (docker engine not reachable). Start Docker Desktop, wait until it's 'Running', then re-run this script."
  }
}

function Wait-ForAgonesControllers {
  param(
    [Parameter()][int]$TimeoutSeconds = 300,
    [Parameter()][int]$PollSeconds = 5
  )

  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  while ((Get-Date) -lt $deadline) {
    try {
      $podsJson = & kubectl get pods -n agones-system -o json 2>$null
      if ($LASTEXITCODE -ne 0 -or -not $podsJson) {
        Write-Info "Waiting for agones-system namespace/pods to appear..."
        Start-Sleep -Seconds $PollSeconds
        continue
      }

      $pods = $podsJson | ConvertFrom-Json
      if (-not $pods.items -or $pods.items.Count -eq 0) {
        Write-Info "Waiting for Agones controller pods to be created..."
        Start-Sleep -Seconds $PollSeconds
        continue
      }

      $notReady = @()
      foreach ($p in $pods.items) {
        $phase = $p.status.phase
        $containers = @($p.status.containerStatuses | ForEach-Object { $_ })
        $allContainersReady = ($containers.Count -gt 0) -and ($containers | Where-Object { -not $_.ready }).Count -eq 0
        if ($phase -ne 'Running' -or -not $allContainersReady) {
          $notReady += [pscustomobject]@{
            Name  = $p.metadata.name
            Phase = $phase
            Ready = $allContainersReady
          }
        }
      }

      if ($notReady.Count -eq 0) {
        Write-Info "Agones controller pods are Running and Ready."
        return
      }

      $summary = ($notReady | ForEach-Object { "$($_.Name) phase=$($_.Phase) ready=$($_.Ready)" }) -join "; "
      Write-Info "Waiting for Agones controller pods: $summary"
    } catch {
      Write-Info "Waiting for Agones controllers (transient error): $($_.Exception.Message)"
    }

    Start-Sleep -Seconds $PollSeconds
  }

  throw "Timed out waiting for Agones controller pods to be Running/Ready (timeout=${TimeoutSeconds}s). Check: kubectl get pods -n agones-system"
}

try {
  $isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
  ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  if (-not $isAdmin) {
    Write-Warn "Not running as Administrator. This may still work, but for the smoothest experience (ports + networking), re-run PowerShell as Administrator."
  }

  Assert-Command -Name minikube -Hint "Install Minikube and ensure it's on PATH."
  Assert-Command -Name kubectl -Hint "Install kubectl and ensure it's on PATH."
  Assert-Command -Name helm -Hint "Install Helm and ensure it's on PATH."
  Assert-DockerDesktopRunning

  Invoke-External -Exe minikube -Args @(
    'start',
    '--cpus=3',
    '--memory=4000mb',
    '--driver=docker',
    '--ports=7000-7100:7000-7100/udp'
  )

  # Ensure we're pointed at the Minikube cluster.
  Invoke-External -Exe kubectl -Args @('cluster-info')

  # Install Agones (Helm) with the requested Gameserver port range.
  # Repo URL is the official Agones stable chart repository.
  Invoke-External -Exe helm -Args @('repo', 'add', 'agones', 'https://agones.dev/chart/stable', '--force-update')
  Invoke-External -Exe helm -Args @('repo', 'update')
  Invoke-External -Exe helm -Args @(
    'upgrade', '--install', 'agones', 'agones/agones',
    '--namespace', 'agones-system',
    '--create-namespace',
    '--set', 'gameservers.minPort=7000',
    '--set', 'gameservers.maxPort=7100'
  )

  Wait-ForAgonesControllers -TimeoutSeconds 300 -PollSeconds 5

  Write-Info "Setup complete."
  Write-Info "Next: kubectl apply -f .\fleet.yaml"
  Write-Info "Then: kubectl get gs"
} catch {
  Write-Err $_.Exception.Message
  exit 1
}

