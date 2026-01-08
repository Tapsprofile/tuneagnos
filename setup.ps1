<#
.SYNOPSIS
    Sets up a local Agones environment on Minikube for Windows 11.
.DESCRIPTION
    This script verifies dependencies, starts Minikube with gaming optimizations,
    and installs Agones via Helm.
.NOTES
    Author: Senior Gaming SRE
    Date: 2026-01-08
#>

$ErrorActionPreference = "Stop"

function Write-Status {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "[SUCCESS] $Message" -ForegroundColor Green
}

function Write-ErrorMsg {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Test-Command {
    param([string]$Name)
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "'$Name' is not installed or not in the PATH. Please install it and try again."
    }
}

try {
    Write-Status "Verifying prerequisites..."
    Test-Command "minikube"
    Test-Command "kubectl"
    Test-Command "helm"
    Test-Command "docker"
    Write-Success "All prerequisites found."

    Write-Status "Starting Minikube (CPUs=3, Memory=4000MB, Driver=docker)..."
    # Exposing UDP ports for Xonotic
    minikube start --cpus=3 --memory=4000mb --driver=docker --ports=7000-7100:7000-7100/udp

    if ($LASTEXITCODE -ne 0) {
        throw "Minikube failed to start."
    }
    Write-Success "Minikube started successfully."

    Write-Status "Adding Agones Helm repository..."
    helm repo add agones https://agones.dev/chart/stable
    helm repo update

    Write-Status "Installing Agones (Namespace: agones-system)..."
    # Create namespace if it doesn't exist
    kubectl create namespace agones-system --dry-run=client -o yaml | kubectl apply -f -

    # Install Agones with specified port range
    helm upgrade --install agones agones/agones `
        --namespace agones-system `
        --set "agones.allocator.http.enabled=false" `
        --set "gameservers.minPort=7000" `
        --set "gameservers.maxPort=7100"

    if ($LASTEXITCODE -ne 0) {
        throw "Agones Helm installation failed."
    }
    Write-Success "Agones Helm chart applied."

    Write-Status "Waiting for Agones controller pods to be ready..."
    # Wait for the controller deployment
    kubectl wait --namespace agones-system `
        --for=condition=available deployment/agones-controller `
        --timeout=300s

    if ($LASTEXITCODE -ne 0) {
        Write-ErrorMsg "Timed out waiting for Agones controller."
        exit 1
    }
    
    Write-Success "Agones is up and running!"
    Write-Status "You can now deploy your fleet using: kubectl apply -f fleet.yaml"

} catch {
    Write-ErrorMsg $_.Exception.Message
    exit 1
}
