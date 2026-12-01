# Architecture

## Overview

```mermaid
flowchart LR
  user([Internet user]) -->|HTTP :80| alb

  subgraph vpc["VPC 10.20.0.0/16 — us-east-1"]
    subgraph pub["Public subnets 10.20.1.0/24 · 10.20.2.0/24"]
      alb[Application Load Balancer]
      nat[NAT gateway]
    end
    subgraph appnet["Private app subnets 10.20.11.0/24 · 10.20.12.0/24"]
      server["k3s server<br/>(API, etcd, ArgoCD)"]
      subgraph asg["Auto Scaling Group (min 2, max 4)"]
        w1["worker AZ a<br/>Traefik · app pods"]
        w2["worker AZ b<br/>Traefik · app pods"]
      end
    end
    subgraph dbnet["Isolated DB subnets 10.20.21.0/24 · 10.20.22.0/24"]
      rds[(RDS PostgreSQL)]
    end
  end

  alb -->|NodePort 30080| w1 & w2
  w1 & w2 -->|5432 TLS| rds
  server -. etcd snapshots .-> s3b[(S3 backups)]
  alb -. access logs .-> s3l[(S3 logs)]
  w1 -. Loki chunks .-> s3l
  appnet -->|egress| nat --> igw((IGW))
```

| Layer | Component | Where |
|---|---|---|
| Entry | Application Load Balancer, listener HTTP 80, health check `/healthz` | public subnets, 2 AZs |
| Ingress | Traefik (bundled with k3s), NodePort 30080, retry middleware | every node |
| Compute | k3s server (EC2) + workers (Launch Template + ASG, target tracking CPU 60 %) | private app subnets |
| Application | FastAPI container, 2–6 replicas (HPA), spread over AZs, PDB | Kubernetes namespace `app` |
| Data | RDS PostgreSQL 16, encrypted, TLS forced, password in Secrets Manager | isolated DB subnets |
| Storage | S3 logs (ALB, Loki), S3 backups (etcd snapshots), S3 state | regional |
| Delivery | ArgoCD (app-of-apps), GitHub Actions (Terraform + app pipelines), GHCR | cluster / GitHub |
| Observability | Prometheus, Alertmanager, Grafana, Loki, Alloy | namespace `monitoring` |

## Request path

1. The browser calls the ALB DNS name on port 80.
2. The ALB forwards to a **healthy worker node** on NodePort 30080 (only the ALB security group may do that).
3. Traefik matches the path: `/` → service `cloud5-app`, `/argocd` → ArgoCD, `/grafana` → Grafana.
4. The pod answers, after recording the visit in PostgreSQL over TLS (only the nodes security group may reach 5432).

## Delivery path

```mermaid
flowchart LR
  dev[Developer] -->|PR| gh[GitHub]
  gh -->|infra PR| ci1["terraform.yml<br/>fmt · validate · tflint · trivy · plan"]
  ci1 -->|merge + approval| tf[terraform apply] --> aws[(AWS)]
  gh -->|app change| ci2["app.yml<br/>tests · build · trivy · push GHCR"]
  ci2 -->|commit new tag| gitops[gitops/app]
  gitops -->|watched by| argo[ArgoCD] -->|sync| k3s[k3s cluster]
```

- **Terraform owns the infrastructure**, ArgoCD owns what runs inside the cluster. CI never runs `kubectl`.
- Deploying a new application version = a commit changing the image tag in `gitops/app/kustomization.yaml`.

## Boot sequence of a fresh environment (`make up`)

| Step | Duration (approx.) |
|---|---|
| VPC, subnets, NAT, S3, security groups | 2–3 min |
| RDS PostgreSQL | 6–9 min |
| ALB, target group, k3s server, Launch Template, ASG | 1–2 min |
| k3s install, ArgoCD install, root app sync | 3–4 min |
| Workers join, app + monitoring pulled and started | 2–4 min |
| **Total until the app answers** | **≈ 15–20 min** |

## Self-healing at every layer

| Failure | What repairs it | Time |
|---|---|---|
| A pod crashes | Kubernetes Deployment (liveness probe) | seconds |
| A worker node dies | ALB health check removes it; pods rescheduled (toleration 30 s); ASG launches a replacement that joins the cluster by itself | ~20 s for traffic, ~4 min for capacity |
| Someone edits the cluster by hand | ArgoCD `selfHeal` restores the Git state | ~3 min |
| Someone changes AWS by hand | `terraform plan` shows the drift; next apply restores it | next pipeline run |
| Load increases | HPA adds pods (CPU 60 %), ASG adds nodes (CPU 60 %) | 1–5 min |
