## DevOps on Steroids POC (Windows 11): Xonotic on Agones + Kubernetes (Minikube)

This repo gives you a **fully local** Xonotic dedicated server fleet managed by **Agones** on **Kubernetes**, running on **Minikube (Docker driver)** on Windows 11 Pro.

### Prerequisites (Windows 11 Pro)

- **Docker Desktop** installed and running (WSL2 backend recommended)
- **Minikube**
- **kubectl**
- **Helm**
- **Xonotic Windows client** installed (to connect and play)

### Run setup (PowerShell as Administrator)

1. Open **PowerShell (Admin)**:
   - Start Menu → search **PowerShell** → right-click → **Run as administrator**

2. From the repo folder, run:

```powershell
pwsh -ExecutionPolicy Bypass -File .\setup.ps1
```

This will:
- Start Minikube with `--driver=docker`, CPU/memory tuned for a laptop POC
- Map **UDP 7000–7100** from Minikube to your localhost
- Install Agones (with `gameservers.minPort=7000` and `gameservers.maxPort=7100`)
- Wait until Agones controllers are ready

### Deploy Xonotic game servers (Fleet + Autoscaler)

Apply the manifest:

```powershell
kubectl apply -f .\fleet.yaml
```

Watch GameServers come up:

```powershell
kubectl get gs
```

You should see **2 Ready** servers maintained by the FleetAutoscaler.

### Find the IP/Port to connect

Get the allocated GameServer port(s):

```powershell
kubectl get gs -o wide
```

Look at the `PORT` column for a Ready server (it will be within **7000–7100**).

Because Minikube is started with a localhost UDP port mapping, you connect using:

- **IP**: `127.0.0.1`
- **Port**: `<PORT shown by kubectl get gs>`

### Connect from the Xonotic Windows client

1. Launch **Xonotic**
2. Open multiplayer / server browser
3. Use **Direct Connect** (or console) with:
   - `127.0.0.1:<PORT>`

### Troubleshooting (quick hits)

- **No ports / can’t connect**: verify Minikube started with the `--ports=7000-7100:7000-7100/udp` flag and that Windows Firewall isn’t blocking UDP on that range.
- **Agones not ready**: run:

```powershell
kubectl get pods -n agones-system -o wide
```

