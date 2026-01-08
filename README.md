## DevOps on Steroids POC: Xonotic on Agones (Windows 11 + Minikube)

This repo sets up a **local Xonotic dedicated server fleet** managed by **Agones** on a **local Kubernetes (Minikube)** cluster, optimized for quick iteration on a Windows 11 Pro laptop.

### Prereqs (Windows 11)

- **Docker Desktop** installed and running (Kubernetes in Docker mode via Minikube `--driver=docker`)
- **Minikube** (`minikube`)
- **kubectl** (`kubectl`)
- **Helm** (`helm`)
- **Xonotic Windows client** installed (to connect)

### Run (PowerShell as Administrator)

1. Open **PowerShell as Administrator**:
   - Start Menu → search **PowerShell** → right-click → **Run as administrator**

2. From this repo folder, run the setup script:

```powershell
pwsh -ExecutionPolicy Bypass -File .\setup.ps1
```

This will:
- Start Minikube with the **docker** driver and gaming-friendly resources
- Map **UDP ports 7000–7100** from your laptop to the Minikube node
- Install Agones via Helm with `gameservers.minPort=7000` and `gameservers.maxPort=7100`
- Wait until Agones controller pods are **Running/Ready**

3. Deploy the Xonotic Fleet + Autoscaler:

```powershell
kubectl apply -f .\fleet.yaml
```

### Find the server IP/Port (and connect)

Wait until you have **Ready** servers:

```powershell
kubectl get fleet
kubectl get gs
```

To print just what you need (state + port):

```powershell
kubectl get gs -o custom-columns=NAME:.metadata.name,STATE:.status.state,PORT:.status.ports[0].port
```

Now connect from your **Xonotic Windows client** to:

- **Address**: `127.0.0.1`
- **Port**: the `PORT` shown above (should be in **7000–7100**)

Example: `127.0.0.1:7005`

### Cleanup

```powershell
kubectl delete -f .\fleet.yaml
helm uninstall agones -n agones-system
minikube stop
```

