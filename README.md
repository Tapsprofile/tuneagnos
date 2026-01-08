# Agones Xonotic POC on Windows 11

This project provides a "DevOps on Steroids" local setup for running a Xonotic game server fleet managed by Agones on Kubernetes (Minikube).

## Prerequisites

Ensure the following are installed and added to your PATH:
- **Docker Desktop** (Start this before running the script)
- **Minikube**
- **Kubectl**
- **Helm**
- **PowerShell 7 (pwsh)** (Recommended)

## Setup Instructions

1.  **Open PowerShell as Administrator**
    - Search for "PowerShell" in the Start menu, right-click, and select "Run as administrator".

2.  **Run the Setup Script**
    Navigate to the directory containing these files and run:
    ```powershell
    ./setup.ps1
    ```
    *This script verifies dependencies, starts Minikube with the required port ranges and resources, and installs Agones.*

3.  **Deploy the Game Server Fleet**
    Once the setup script completes successfully, deploy the Xonotic fleet:
    ```powershell
    kubectl apply -f fleet.yaml
    ```

4.  **Verify Deployment**
    Watch the fleet spin up (it ensures 2 ready servers):
    ```powershell
    kubectl get fleet
    kubectl get gameservers
    ```

## Connecting to the Server

1.  **Find the IP and Port**
    Run the following command to list your running game servers:
    ```powershell
    kubectl get gameservers
    ```
    Look for the `ADDRESS` and `PORT` columns.
    - **ADDRESS**: Usually `127.0.0.1` (localhost) because of the Minikube port mapping.
    - **PORT**: A port between `7000` and `7100` (e.g., `7001`).

2.  **Connect via Xonotic Client**
    - Launch **Xonotic** on your Windows machine.
    - Open the console (usually `~` or `Shift+Esc`).
    - Type the connect command using the address and port found above:
      ```
      connect 127.0.0.1:<PORT>
      ```
      *(Example: `connect 127.0.0.1:7054`)*

## Troubleshooting

- **Minikube IP**: If `127.0.0.1` doesn't work, check the Minikube IP: `minikube ip`.
- **Pending Pods**: If pods stick in `Pending`, check resources: `kubectl describe pod <pod-name>`.
- **Firewall**: Ensure Windows Firewall allows Docker and the port range 7000-7100/udp.

## Cleanup

To stop and delete the Minikube cluster:
```powershell
minikube delete
```
