# Check for required tools
$requiredTools = @("minikube", "kubectl", "helm", "docker")
$missingTools = @()

Write-Host "Checking prerequisites..." -ForegroundColor Cyan

foreach ($tool in $requiredTools) {
    if (Get-Command $tool -ErrorAction SilentlyContinue) {
        Write-Host "  [OK] $tool is installed." -ForegroundColor Green
    } else {
        Write-Host "  [FAIL] $tool is NOT installed." -ForegroundColor Red
        $missingTools += $tool
    }
}

if ($missingTools.Count -gt 0) {
    Write-Error "Missing required tools: $($missingTools -join ', '). Please install them and try again."
    exit 1
}

# Start Minikube with optimized settings
Write-Host "`nStarting Minikube (this may take a while)..." -ForegroundColor Cyan
# Using docker driver, 3 CPUs, 4GB RAM, and exposing UDP ports 7000-7100
# The ports flag maps the container ports to the host so we can connect from Windows.
minikube start --cpus=3 --memory=4000mb --driver=docker --ports=7000-7100:7000-7100/udp

if ($LASTEXITCODE -ne 0) {
    Write-Error "Minikube failed to start."
    exit 1
}

Write-Host "Minikube started successfully." -ForegroundColor Green

# Install Agones
Write-Host "`nInstalling Agones via Helm..." -ForegroundColor Cyan

# Add Agones repo
helm repo add agones https://agones.dev/chart/stable
helm repo update

# Install Agones with specified port range
# --wait ensures Helm waits for the installation to be ready
helm upgrade --install --wait --create-namespace --namespace agones-system agones agones/agones --set gameservers.minPort=7000 --set gameservers.maxPort=7100

if ($LASTEXITCODE -ne 0) {
    Write-Error "Agones installation failed."
    exit 1
}

Write-Host "Agones installed successfully." -ForegroundColor Green

# Wait for Agones Controller to be running (Double check via kubectl)
Write-Host "`nVerifying Agones Controller status..." -ForegroundColor Cyan
try {
    kubectl wait --for=condition=ready pod -l app=agones-controller -n agones-system --timeout=60s
    Write-Host "Agones Controller is Ready." -ForegroundColor Green
} catch {
    Write-Warning "Timed out waiting for Agones Controller. It might still be starting up."
}

Write-Host "`nSetup Complete! You can now apply the fleet configuration:" -ForegroundColor Green
Write-Host "kubectl apply -f fleet.yaml" -ForegroundColor White
