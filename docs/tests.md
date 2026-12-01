# Tests

Each runtime test is a script under `scripts/tests/`; its output is saved in `docs/evidence/<test>-<env>.txt`
and serves as evidence in the report.

| # | Test (brief) | How | Command | Expected result |
|---|---|---|---|---|
| 1 | Validation | `terraform validate` on every root | `make validate` (and CI) | `Success! The configuration is valid.` ×4 |
| 2 | Planification | readable plan before any change | `make plan ENV=dev`, PR comment | `Plan: N to add, 0 to change, 0 to destroy` |
| 3 | Déploiement | create the whole platform | `make up ENV=dev` (or merge → CI apply) | resources created, app answers |
| 4 | Accès Web | open the ALB URL | `make test-web` | HTTP 200, page rendered |
| 5 | Répartition | 40 requests through the ALB | `make test-distribution` | ≥ 2 pods and ≥ 2 AZs serve requests |
| 6 | Panne | terminate a worker under traffic | `make test-failover` | availability ≥ 95 %, ASG launches a replacement |
| 7 | Auto Scaling | desired capacity 2 → 3 | `make test-scaling` | 3 instances InService, new node Ready in k8s |
| 8 | Sécurité DB | connect to RDS from the Internet | `make test-db-security` | timeout from the Internet, OK from a pod |
| 9 | Destruction | `terraform destroy` | `make down ENV=dev` | `All clear: nothing billable left running` |

Additional checks:

| Check | How |
|---|---|
| Static analysis | tflint (all rules) + Trivy IaC on every PR |
| Unit tests of the app | `make app-test` (pytest, 4 tests) and the app pipeline |
| Container image scan | Trivy in the app pipeline |
| GitOps self-healing | `make k3s CMD="kubectl -n app scale deploy cloud5-app --replicas=1"` → ArgoCD restores the Git state within ~3 min |
| Pod self-healing | `make k3s CMD="kubectl -n app delete pod -l app.kubernetes.io/name=cloud5-app --wait=false"` → new pods immediately |

## Demo script (defense)

1. Show the PR with the plan comment and the green checks; show the approval gate on test/prod.
2. Open the app, refresh: pod / instance / AZ change, the visit counter grows (RDS).
3. Open Grafana → dashboard "Cloud5": requests per AZ and per pod live.
4. `make test-failover` while Grafana is open: a node disappears, traffic continues, the ASG replaces it.
5. In Grafana → Explore → Loki: logs of the pod that died with its node are still there.
6. Scale the deployment by hand → ArgoCD reverts it.
7. `make down` → "All clear".

## Results — dev, 1 December 2026 (evidence in `docs/evidence/`)

| Test | Result | Key figures |
|---|---|---|
| Validation | PASS | 4 roots valid; CI static checks green (fmt, validate, tflint, Trivy) |
| Planification | PASS | dev plan published on the PR and in the job summary |
| Déploiement | PASS | apply through the pipeline in 10 min 11 s; app answering ≈ 5 min later (k3s + ArgoCD) |
| Accès Web | PASS | HTTP 200, database `connected` |
| Répartition | PASS | 40 requests: 20 / 20 across us-east-1a / us-east-1b, 2 instances, 2 pods |
| Sécurité DB | PASS | `PubliclyAccessible=False`, endpoint resolves to 10.20.22.85 (private), TCP from the Internet times out, only `nodes-sg` allowed on 5432, pod → RDS OK |
| Auto Scaling | PASS | desired 2 → 3: third instance InService in 16 s, joined Kubernetes (Ready) automatically |
| Panne | PASS | 237 requests during the failure, **97.89 %** successful; replacement launched by the ASG 12 s after the termination |
| Destruction | see `destroy-dev.txt` | `make down` + billable-resources check |

**Failover analysis.** The failover test started while the scale-in of the previous test (3 → 2) was still
terminating another node: the cluster lost **two of its three workers within ten seconds**. Five requests failed
over a 14-second window (3 × HTTP 502 from the ALB while a target was being drained, 2 client timeouts) before the
ALB health checks and Kubernetes rescheduling converged. The Prometheus pod was on one of the terminated nodes:
Grafana panels showed "No data" until it was rescheduled — the documented limit of node-local metrics storage
(ADR-016). Improvements: the scaling test now waits for the scale-in to finish; production would add an ASG
lifecycle hook that drains the Kubernetes node before termination, and persistent volumes for Prometheus.
