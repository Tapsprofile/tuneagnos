<#
.SYNOPSIS
    Sets up a local Agones environment on Minikube for a Windows 11 Pro "DevOps on Steroids" POC.

.DESCRIPTION
    This script performs the following:
    1. Verifies prerequisites (minikube, kubectl, helm, docker).
    2. Starts a Minikube cluster with the docker driver and specific resource/port configurations.
    3. Installs Agones via Helm.
    4. Waits for Agones to be ready.

.NOTES
    Run this script as Administrator.
#>

$ErrorActionPreference = "Stop"

function Assert-CommandExists {
    param (
        [string]$CommandName
    )
    if (-not (Get-Command -Name $CommandName -ErrorAction SilentlyContinue)) {
        Write-Error "Prerequisite missing: '$CommandName' is not installed or not in your PATH. Please install it and try again."
    }
    Write-Host "Found '$CommandName'." -ForegroundColor Green
}

Write-Host "=== Starting Agones Local Setup ===" -ForegroundColor Cyan

# 1. Verify Prerequisites
Write-Host "`n[1/4] Verifying prerequisites..." -ForegroundColor Yellow
Assert-CommandExists "minikube"
Assert-CommandExists "kubectl"
Assert-CommandExists "helm"
Assert-CommandExists "docker"

# Check if Docker Desktop is running (via docker info)
try {
    $null = docker info
    Write-Host "Docker daemon is running." -ForegroundColor Green
}
catch {
    Write-Error "Docker daemon is not running. Please start Docker Desktop and try again."
}

# 2. Start Minikube
Write-Host "`n[2/4] configuring and starting Minikube..." -ForegroundColor Yellow
$minikubeStatus = minikube status --format='{{.Host}}' -p minikube 2>$null

if ($minikubeStatus -eq "Running") {
    Write-Host "Minikube is already running." -ForegroundColor Cyan
}
else {
    Write-Host "Starting Minikube with gaming-optimized resources..." -ForegroundColor Cyan
    # Using specific ports range 7000-7100 for game servers
    minikube start --cpus=3 --memory=4000mb --driver=docker --ports=7000-7100:7000-7100/udp
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to start Minikube."
    }
}

# 3. Install Agones via Helm
Write-Host "`n[3/4] Installing Agones via Helm..." -ForegroundColor Yellow

# Add Agones Helm repo if not present
$helmRepos = helm repo list
if ($helmRepos -notmatch "agones") {
    helm repo add agones https://agones.dev/chart/stable
    helm repo update
}

# Create agones-system namespace if not exists (Helm can do this with --create-namespace but good to be explicit/safe)
# Check if Agones is already installed
$helmList = helm list --namespace agones-system
if ($helmList -match "agones") {
    Write-Host "Agones is already installed. Upgrading to ensure config..." -ForegroundColor Cyan
}

# Install/Upgrade Agones
# We must use the gameservers.minPort and gameservers.maxPort to match the minikube port mapping
helm upgrade --install agones agones/agones `
    --namespace agones-system `
    --create-namespace `
    --set "gameservers.minPort=7000" `
    --set "gameservers.maxPort=7100"

if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to install Agones."
}

# 4. Wait for Agones Controller
Write-Host "`n[4/4] Waiting for Agones controller pods to be ready..." -ForegroundColor Yellow
kubectl rollout status deployment/agones-controller -n agones-system --timeout=120s

if ($LASTEXITCODE -eq 0) {
    Write-Host "`n=== Setup Complete! ===" -ForegroundColor Green
    Write-Host "You can now apply your fleet configuration using:"
    Write-Host "kubectl apply -f fleet.yaml"
}
else {
    Write-Error "Agones controller failed to start within the timeout."
}
