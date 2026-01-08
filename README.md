# Local Agones Xonotic POC on Windows 11

This project provides a "DevOps on Steroids" local setup for running a Xonotic game server fleet managed by Agones on Kubernetes (Minikube).

## Prerequisites

Ensure you have the following installed on your Windows 11 Pro machine:

1.  **Docker Desktop** (with Kubernetes enabled or just Docker engine for Minikube docker driver)
2.  **Minikube**
3.  **Kubectl**
4.  **Helm**
5.  **PowerShell** (pwsh)

## Setup

1.  Open PowerShell as **Administrator**.
2.  Navigate to this directory.
3.  Run the setup script:

    ```powershell
    ./setup.ps1
    ```

    This script will:
    - Start Minikube with gaming-optimized resources (3 CPUs, 4GB RAM) and port mappings.
    - Install Agones into the `agones-system` namespace.
    - Configure the game server port range to 7000-7100.

## Deploying the Game Server Fleet

Once the setup script completes successfully, deploy the Xonotic fleet:

```powershell
kubectl apply -f fleet.yaml
```

This creates:
- A **Fleet** of Xonotic servers.
- A **FleetAutoscaler** that maintains a buffer of 2 ready servers.

## Connecting to the Game

1.  Check the status of your game servers:

    ```powershell
    kubectl get gs
    ```

    Wait until the status is `Ready`.

2.  Find the IP and Port:
    Look at the `ADDRESS` and `PORT` columns in the `kubectl get gs` output.
    
    *Note: Since we are running Minikube with the Docker driver and port mapping, the IP will likely be `127.0.0.1` (localhost) or the Minikube IP, but mapped to your local machine.*
    
    If the Address shows the internal Minikube IP, use `minikube ip` to verify, but typically with the `--ports` flag used in setup, you should be able to connect via `localhost:PORT`.

3.  **Connect via Xonotic Client**:
    - Open Xonotic.
    - Go to **Multiplayer** -> **Address**.
    - Enter `127.0.0.1:PORT` (replace PORT with the port assigned to one of the game servers, e.g., 7000).
    - Join the game!

## Cleanup

To stop and remove the setup:

```powershell
minikube delete
```
