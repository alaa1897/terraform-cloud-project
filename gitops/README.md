# GitOps — everything inside the cluster comes from this folder

Terraform creates the infrastructure and installs ArgoCD. The k3s server then applies a single **root**
Application pointing at `gitops/apps/` (app-of-apps pattern). From there ArgoCD continuously reconciles the
cluster with Git: any manual change is reverted (`selfHeal`), anything removed from Git is deleted (`prune`).

```
gitops/
├── apps/                      # ArgoCD Applications (children of "root")
│   ├── platform.yaml          #   -> gitops/platform  (ArgoCD ingress)
│   ├── app.yaml               #   -> gitops/app       (the web application)
│   ├── kube-prometheus-stack.yaml   Prometheus, Alertmanager, Grafana (Helm)
│   ├── loki.yaml              #   Loki, log chunks stored in S3 (Helm)
│   └── alloy.yaml             #   Grafana Alloy, ships every pod's logs to Loki (Helm)
├── app/                       # Kustomize: Deployment, Service, Ingress, HPA, PDB, ServiceMonitor, dashboard
└── platform/                  # Ingress exposing ArgoCD on /argocd
```

| URL (through the ALB) | What |
|---|---|
| `/` | the application |
| `/argocd` | ArgoCD UI (`admin`, password: `make argocd-password`) |
| `/grafana` | Grafana (`admin`, password: `make grafana-password`) |

The application image tag in `app/kustomization.yaml` is updated by the app pipeline
(`.github/workflows/app.yml`) after every successful build: deploying = committing to Git.
