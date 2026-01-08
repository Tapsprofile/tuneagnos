## DevOps on Steroids POC (Windows 11): Xonotic on Agones (Minikube)

This repo gives you a **fully local** Xonotic dedicated server managed by **Agones** on **Kubernetes (Minikube)**, with UDP ports exposed to `127.0.0.1`.

### Prerequisites (Windows 11 Pro)

- **Docker Desktop** installed and running (Linux containers)
- **Minikube** installed
- **kubectl** installed
- **Helm** installed
- **PowerShell 7+** (`pwsh`) recommended

### Run as Administrator

1. Open **Windows Terminal** (or PowerShell).
2. Right-click → **Run as administrator**.
3. In the repo folder, run:

```powershell
pwsh -File .\setup.ps1
```

This will:
- Start Minikube using the Docker driver with optimized resources and **UDP port mapping 7000–7100**
- Install Agones into `agones-system`
- Wait for Agones pods to become Ready

### Deploy the Xonotic Fleet

```powershell
kubectl apply -f .\fleet.yaml
```

Wait until you have Ready game servers:

```powershell
kubectl get gs
```

You should see output with columns including `STATE` and `PORT`. The `PORT` will be within **7000–7100**.

If you want an explicit view of address + port:

```powershell
kubectl get gs -o custom-columns=NAME:.metadata.name,STATE:.status.state,ADDRESS:.status.address,PORT:.status.ports[0].port
```

### Connect from the Xonotic Windows Client

1. Install/run the Xonotic client on Windows.
2. Connect to:
   - **Address**: `127.0.0.1`
   - **Port**: the `PORT` shown by `kubectl get gs`

Example: if `kubectl get gs` shows `PORT` = `7003`, connect to **`127.0.0.1:7003`**.

### Troubleshooting

- **Docker Desktop not running**: start Docker Desktop and re-run `.\setup.ps1`.
- **No Ready servers yet**: give it ~30–90 seconds, then re-run `kubectl get gs`.
- **Ports blocked**: ensure Windows Firewall allows UDP on `127.0.0.1` for the chosen port range (7000–7100).
