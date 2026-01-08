# Agones Xonotic Local POC on Windows 11

This project sets up a "DevOps on Steroids" local environment for running a Xonotic game server managed by Agones on Kubernetes (Minikube).

## Prerequisites

Ensure you have the following installed on your Windows 11 Pro machine:
-   [Docker Desktop](https://www.docker.com/products/docker-desktop) (configured to use WSL 2 backend)
-   [Minikube](https://minikube.sigs.k8s.io/docs/start/)
-   [Kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl-windows/)
-   [Helm](https://helm.sh/docs/intro/install/)
-   [PowerShell 7 (pwsh)](https://github.com/PowerShell/PowerShell) (Recommended, though Windows PowerShell 5.1 should work)
-   [Xonotic Game Client](https://xonotic.org/) (to connect and play)

## Setup Instructions

1.  **Open PowerShell as Administrator.**
2.  Navigate to this directory.
3.  Run the setup script:

    ```powershell
    .\setup.ps1
    ```

    This script will:
    -   Start Minikube with `docker` driver.
    -   Expose UDP ports 7000-7100.
    -   Install Agones into the cluster.

4.  **Deploy the Game Servers:**

    Once the setup is complete, deploy the Xonotic Fleet and Autoscaler:

    ```powershell
    kubectl apply -f fleet.yaml
    ```

## Connecting to the Game Server

1.  **Get the Connection Info:**

    Wait a few moments for the game servers to spin up, then run:

    ```powershell
    kubectl get gs
    ```

    Look for the `STATUS` column showing `Ready`. Note the `ADDRESS` (usually IP of minikube) and `PORT`.
    
    *Example Output:*
    ```text
    NAME             STATUS   ADDRESS     PORT   NODE       AGE
    xonotic-abcde    Ready    127.0.0.1   7003   minikube   30s
    xonotic-fghij    Ready    127.0.0.1   7001   minikube   30s
    ```
    
    Since we are using the `docker` driver with port mapping, the `ADDRESS` might show the internal container IP or Minikube IP. However, because we mapped ports `7000-7100:7000-7100/udp` in `minikube start`, you should be able to connect via **localhost (127.0.0.1)** on the mapped port.

2.  **Play Xonotic:**

    -   Launch Xonotic on your Windows machine.
    -   Open the Multiplayer menu.
    -   In the Address field, type: `127.0.0.1:<PORT>` (e.g., `127.0.0.1:7003`).
    -   Click Join.

## Troubleshooting

-   **Minikube Start Fails:** Ensure Docker Desktop is running and you have virtualization enabled in your BIOS.
-   **Agones Installation Fails:** Check `helm list -n agones-system` and `kubectl get pods -n agones-system` for errors.
-   **Cannot Connect:**
    -   Verify firewall settings allow UDP traffic on ports 7000-7100.
    -   Try connecting using the Minikube IP directly (`minikube ip`) if localhost fails.

## Cleanup

To stop and delete the local cluster:

```powershell
minikube delete
```
