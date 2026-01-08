<#
.SYNOPSIS
    Sets up a local Agones environment on Minikube for Windows 11.
    
.DESCRIPTION
    This script verifies prerequisites, starts Minikube with gaming-optimized resources,
    and installs Agones via Helm.
    
.NOTES
    Author: Senior Gaming SRE
    Date: 2026-01-08
#>

$ErrorActionPreference = "Stop"

function Assert-CommandExists {
    param (
        [string]$CommandName
    )
    if (-not (Get-Command -Name $CommandName -ErrorAction SilentlyContinue)) {
        Write-Error "Prerequisite '$CommandName' is missing. Please install it and try again."
    }
    Write-Host "Found '$CommandName'." -ForegroundColor Green
}

Write-Host "Checking prerequisites..." -ForegroundColor Cyan
Assert-CommandExists "minikube"
Assert-CommandExists "kubectl"
Assert-CommandExists "helm"
Assert-CommandExists "docker"

Write-Host "`nStarting Minikube (this may take a few minutes)..." -ForegroundColor Cyan
# Using docker driver with port mapping for game server UDP traffic
# Mapping ports 7000-7100 for UDP traffic to allow direct connection from host
try {
    minikube start --cpus=3 --memory=4000mb --driver=docker --ports=7000-7100:7000-7100/udp
}
catch {
    Write-Error "Failed to start Minikube. Ensure Docker Desktop is running."
}

Write-Host "`nVerifying Kubernetes context..." -ForegroundColor Cyan
kubectl config use-context minikube

Write-Host "`nSetting up Agones via Helm..." -ForegroundColor Cyan
helm repo add agones https://agones.dev/chart/stable
helm repo update

# Create namespace if it doesn't exist
$namespace = Get-Content -Path "agones-system" -ErrorAction SilentlyContinue
if (-not (kubectl get namespace agones-system --ignore-not-found)) {
    kubectl create namespace agones-system
}

# Install Agones with custom port range matching Minikube port mapping
Write-Host "Installing Agones (version 1.45.0 or latest)..." -ForegroundColor Cyan
try {
    helm upgrade --install agones agones/agones `
        --namespace agones-system `
        --set gameservers.minPort=7000 `
        --set gameservers.maxPort=7100 `
        --set "agones.controller.resources.requests.cpu=100m" `
        --set "agones.controller.resources.requests.memory=128Mi"
}
catch {
    Write-Error "Failed to install Agones via Helm."
}

Write-Host "`nWaiting for Agones controller to be ready..." -ForegroundColor Cyan
try {
    kubectl rollout status deployment/agones-controller -n agones-system --timeout=120s
}
catch {
    Write-Warning "Timed out waiting for agones-controller. It might still be starting up."
}

Write-Host "`nSetup Complete!" -ForegroundColor Green
Write-Host "You can now apply the fleet manifest using:"
Write-Host "kubectl apply -f fleet.yaml" -ForegroundColor Yellow
