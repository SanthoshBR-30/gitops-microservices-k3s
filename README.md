# GitOps Platform on Kubernetes

An end-to-end GitOps pipeline for an 11-service microservices app, running on a single-node **k3s** cluster (WSL2) with no cloud provider. Code pushed to `main` is built, scanned, published, and rolled out to the cluster automatically, with monitoring, logging, and autoscaling included.

The application is Google's [Online Boutique](https://github.com/GoogleCloudPlatform/microservices-demo). The original GitOps design was an AWS stack (EKS, ALB, Route 53, ACM, ECR); this repo adapts it to run anywhere, replacing every AWS-specific component.

## Architecture

```mermaid
flowchart LR
    Dev["Developer"] -->|git push| GH["GitHub repo"]
    GH -->|"push to main, src/**"| GHA["GitHub Actions<br/>detect changes, build, Trivy scan, push"]
    GHA -->|"image tag sha-commit"| GHCR[("GHCR")]

    subgraph K3S["k3s cluster (WSL2)"]
        IU["ArgoCD Image Updater"]
        ARGO["ArgoCD<br/>Kustomize + Helm"]
        subgraph APP["namespace: boutique-app"]
            SVC["11 microservices + redis-cart"]
            HPA["HPA: frontend 1-6"]
            LG["Load generator"]
        end
        ENVOY["Envoy Gateway<br/>Gateway API"]
        subgraph OBS["observability"]
            PROM["Prometheus + Alertmanager"]
            GRAF["Grafana"]
            LOKI["Loki"]
            ALLOY["Alloy"]
        end
    end

    IU -->|"polls for new tags"| GHCR
    IU -->|"commits new tag"| GH
    ARGO -->|"pulls and syncs"| GH
    ARGO -->|"deploys"| APP
    GHCR -->|"image pull"| SVC
    LG --> SVC
    HPA --> SVC
    Browser["Browser<br/>*.localtest.me:8080"] -->|"kubectl port-forward"| ENVOY
    ENVOY -->|"HTTPRoute by hostname"| SVC
    ENVOY --> ARGO
    ENVOY --> GRAF
    ENVOY --> PROM
    PROM -->|"scrapes"| SVC
    ALLOY -->|"pod logs"| LOKI
    GRAF -->|"queries"| PROM
    GRAF -->|"queries"| LOKI
```

## What it does

**CI (GitHub Actions)** - `.github/workflows/`
- Triggers on pushes to `main` that touch `src/**`, detects which services changed, and builds only those in parallel (matrix).
- Resolves each service's Dockerfile location (one service keeps it in a subfolder).
- Scans each image with Trivy (HIGH/CRITICAL; reports findings, does not fail the build).
- Pushes to GHCR as `ghcr.io/<owner>/microservices-demo/<service>:sha-<commit>`, with the owner lowercased as GHCR requires.

**CD (ArgoCD + Image Updater)** - `argocd/`
- One ArgoCD `Application` syncs the repo root. A root `kustomization.yaml` renders the in-repo Helm chart plus the HTTPRoute and HPA, with automated sync, pruning, and self-heal.
- ArgoCD Image Updater (v1 `ImageUpdater` resource) watches GHCR for new `sha-*` tags and writes the new tag back to Git (`.argocd-source-boutique-app.yaml`). A code push reaches the cluster with no manual step, about CI time plus its 2-minute check interval.

**Routing** - `gateway-api-manifests/`, `argocd/httproute.yaml`
- Envoy Gateway implements the Kubernetes Gateway API (replacing the AWS Load Balancer Controller and ALB). One shared `Gateway` serves every app through `HTTPRoute`s by hostname.

**Observability** - `observability/`
- Metrics: kube-prometheus-stack (Prometheus, Alertmanager, Grafana).
- Logs: Loki (single-binary, filesystem storage, 72h retention) fed by Grafana Alloy, which tails pod logs from the `boutique-app` and `argocd` namespaces. The Loki data source is provisioned through Helm values, so it survives restarts.

**Autoscaling** - `scaling/frontend-hpa.yaml`
- HPA scales the frontend from 1 to 6 replicas on CPU. The 5% target is intentionally low so the bundled load generator triggers scale-up in a demo.

## Stack and versions

| Component | Version |
|---|---|
| k3s | v1.37.2+k3s1 (Traefik disabled) |
| Envoy Gateway | v1.9.1 |
| ArgoCD (Helm chart) | 10.20.0 |
| ArgoCD Image Updater (chart) | 1.5.0 |
| kube-prometheus-stack | 94.2.0 |
| Loki (chart) / Alloy (chart) | 21.6.4 / 1.16.0 |

## Local endpoints

`localtest.me` resolves any subdomain to `127.0.0.1`, so no DNS or hosts-file changes are needed. Start the port-forward (below), then open:

| URL | App |
|---|---|
| http://app.localtest.me:8080 | Online Boutique shop |
| http://argocd.localtest.me:8080 | ArgoCD |
| http://grafana.localtest.me:8080 | Grafana (metrics and Loki logs) |
| http://prometheus.localtest.me:8080 | Prometheus |

## Quick start

Prerequisites: WSL2 with Ubuntu, `kubectl`, `helm`, a GitHub account, and a fork of this repo.

**1. WSL2 settings.** k3s needs cgroup v2 on WSL2. In `%USERPROFILE%\.wslconfig`:

```ini
[wsl2]
memory=10GB
processors=4
swap=4GB
kernelCommandLine = cgroup_no_v1=all
```

Then run `wsl --shutdown` in PowerShell and reopen Ubuntu.

**2. Cluster and Gateway.**

```bash
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--disable traefik" sh -
mkdir -p ~/.kube && sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config && sudo chown $USER:$USER ~/.kube/config

helm install eg oci://docker.io/envoyproxy/gateway-helm --version v1.9.1 -n envoy-gateway-system --create-namespace
kubectl wait --timeout=5m -n envoy-gateway-system deployment/envoy-gateway --for=condition=Available
kubectl apply -f gateway-api-manifests/
```

**3. ArgoCD and its route.**

```bash
helm repo add argo https://argoproj.github.io/argo-helm && helm repo update
helm install argocd argo/argo-cd --version 10.20.0 -n argocd --create-namespace \
  --set 'configs.params.server\.insecure=true' \
  --set 'configs.cm.kustomize\.buildOptions=--enable-helm'
kubectl apply -f argocd/httproute.yaml
```

**4. Image Updater.** It needs a fine-grained GitHub token (Contents: read and write, this repo only) to commit tags back:

```bash
read -s -p "GitHub token: " GHTOKEN; echo
kubectl -n argocd create secret generic repo-gitops-k3s \
  --from-literal=type=git \
  --from-literal=url=https://github.com/<you>/gitops-microservices-k3s.git \
  --from-literal=username=<you> --from-literal=password="$GHTOKEN"
kubectl -n argocd label secret repo-gitops-k3s argocd.argoproj.io/secret-type=repository
unset GHTOKEN

helm install argocd-image-updater argo/argocd-image-updater --version 1.5.0 \
  -n argocd -f argocd/argo-image-updater-values.yaml
kubectl apply -f argocd/image-updater.yaml
```

**5. Deploy the app.** Run CI once so images exist in GHCR (make each package public, or add a pull secret), then:

```bash
kubectl apply -f argocd/argocd-apps/boutique-app.yaml
```

**6. Monitoring and logging.**

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add grafana-community https://grafana-community.github.io/helm-charts
helm repo update

helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack --version 94.2.0 \
  -n monitoring --create-namespace -f observability/helm-values/kube-prom-stack-values.yaml
kubectl apply -f observability/HTTProute-grafana.yaml -f observability/HTTProute-prometheus.yaml

helm install loki grafana-community/loki --version 21.6.4 -n loki --create-namespace \
  -f observability/helm-values/loki-values.yaml
helm install alloy grafana/alloy --version 1.16.0 -n loki \
  -f observability/helm-values/alloy-values.yaml
```

If `helm` times out downloading a chart hosted on GitHub, download the `.tgz` with `curl` and install from the file.

**7. Access.**

```bash
./scripts/port-forward.sh    # background port-forward on 8080
./scripts/health-check.sh    # checks node, app, pods, routes, and free disk
```

Grafana's admin password is generated: `kubectl get secret kube-prometheus-stack-grafana -n monitoring -o jsonpath='{.data.admin-password}' | base64 -d`

## Day-to-day

- **Stop:** `pkill -f "kubectl.*port-forward"; sudo systemctl stop k3s; sudo /usr/local/bin/k3s-killall.sh`
- **Start:** open Ubuntu (k3s starts itself), wait about 5 minutes, then run `./scripts/port-forward.sh` and `./scripts/health-check.sh`.
- Run `git pull` before pushing: Image Updater commits to `main` too.

## Using your own fork

Replace the owner in `argocd/argocd-apps/boutique-app.yaml` (`repoURL`), `argocd/image-updater.yaml`, and `helm-chart/values.yaml` (image repositories, lowercase).

## Known limitations

- Single node, no TLS, localhost only. A browser reaches the cluster through `kubectl port-forward`.
- Alertmanager has no receivers configured, so alerts appear only in its UI.
- Trivy reports vulnerabilities but does not block the pipeline.
- The Gateway and ArgoCD route are bootstrap manifests applied once with `kubectl`, not managed by the app's ArgoCD Application.
- Everything outside the files above (`kubernetes-manifests/`, `kustomize/`, `release/`, `istio-manifests/`, `docs/`) is unmodified upstream Online Boutique material and is not deployed.

## Problems solved while building this

| Problem | Cause | Fix |
|---|---|---|
| k3s crash-looped on WSL2 | cgroup v1 unsupported by this kubelet | `cgroup_no_v1=all` in `.wslconfig` |
| node-exporter `CreateContainerError` | WSL2 root mount is not shared | disabled `hostRootFsMount` |
| Grafana `CrashLoopBackOff` | 256Mi limit caused OOM kills | raised limit to 768Mi |
| Image pushes denied or invalid | GHCR requires lowercase repository names | lowercase the owner in the workflow |
| One service never built | Dockerfile in a subfolder | CI resolves the build context per service |
| WSL I/O errors, k3s down | Windows C: drive full | freed space, kept disk checks in the health script |
| Elasticsearch/ECK too heavy for the laptop | memory and disk use | replaced the ELK stack with Loki and Alloy |

## Credits

Application: [Online Boutique](https://github.com/GoogleCloudPlatform/microservices-demo) by Google (Apache 2.0). GitOps design adapted from [laxmikantagiri/Production-Grade_GitOps-Driven_Microservices-Demo](https://github.com/laxmikantagiri/Production-Grade_GitOps-Driven_Microservices-Demo).
