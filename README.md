# Agones Xonotic POC on Windows 11

This package provides a complete local setup for running a Xonotic game server managed by Agones on Kubernetes (Minikube).

## Prerequisites

Ensure you have the following installed on your Windows 11 machine:

- **Docker Desktop** (Ensure Kubernetes is enabled or just use it as the driver)
- **Minikube**
- **Kubectl**
- **Helm**
- **PowerShell** (version 5.1 or Core 7+)

## Setup Instructions

1.  **Open PowerShell as Administrator**
    - Right-click the Start button or search for "PowerShell", then select "Run as administrator".

2.  **Navigate to the directory containing these files**
    ```powershell
    cd path\to\your\folder
    ```

3.  **Run the Setup Script**
    This script initializes Minikube with the necessary port mappings (UDP 7000-7100) and installs Agones.
    ```powershell
    .\setup.ps1
    ```

4.  **Deploy the Game Servers**
    Once the setup is complete, deploy the Xonotic Fleet and Autoscaler:
    ```powershell
    kubectl apply -f fleet.yaml
    ```

## Connecting to the Server

1.  **Get the Game Server IP and Port**
    Run the following command to see the allocated ports:
    ```powershell
    kubectl get gs
    ```
    Look for the `STATUS` column to be `Ready` and note the `PORT` and `ADDRESS`.
    
    > **Note:** Since we are using the Minikube Docker driver with port mapping, the `ADDRESS` reported by Agones (usually the Minikube IP) is mapped to your localhost.

2.  **Connect via Xonotic Client**
    - Launch **Xonotic** on Windows.
    - Open the console (usually `~` key) or go to Multiplayer > Address.
    - Connect using localhost and the allocated port:
      ```
      connect 127.0.0.1:<PORT>
      ```
      *(Replace `<PORT>` with the port number from step 1, e.g., 7000)*

## Troubleshooting

- **Agones Controller not starting?**
  Run `kubectl get pods -n agones-system` to check status.
- **Can't connect?**
  Ensure Windows Firewall isn't blocking the UDP ports 7000-7100.
- **Minikube fails to start?**
  Try running `minikube delete` and then run the setup script again.

## Architecture

- **Fleet**: Manages a set of warm Xonotic game servers.
- **FleetAutoscaler**: Ensures there are always 2 servers ready to accept players.
- **Minikube**: Runs the Kubernetes cluster locally using Docker containers.
