# Terraform Cloud Platform — k3s, GitOps & Observability on AWS

Modular, secure and reproducible AWS platform built with **Terraform**, running a containerized web app on
**self-managed Kubernetes (k3s)**, deployed by **ArgoCD** (GitOps) and observed with
**Prometheus / Grafana / Loki / Alloy**. Every change goes through a **CI/CD pipeline** that checks, scans and
plans the code before any deployment.

> Built on AWS Academy Learner Lab (us-east-1, no IAM role creation, ~$50 budget).
> Design choices and their trade-offs are recorded in [docs/decisions.md](docs/decisions.md).

## Architecture (target)

```
Developers -> GitHub -> CI (fmt, validate, tflint, trivy, plan) -> approval -> Terraform -> AWS
                    \-> App CI (test, build, scan, push ECR) -> Git tag bump -> ArgoCD -> k3s

VPC 10.20.0.0/16 over 2 AZs
 ├─ public  10.20.1.0/24, 10.20.2.0/24    ALB (HTTP/HTTPS) + NAT gateway
 ├─ app     10.20.11.0/24, 10.20.12.0/24  k3s server + worker ASG (Launch Template)  [egress via NAT]
 └─ db      10.20.21.0/24, 10.20.22.0/24  RDS PostgreSQL                              [no Internet route]
```

## Status

| Component | Status |
|---|---|
| Bootstrap (state bucket, ECR) | ✅ |
| `network` module | ✅ |
| CI pipeline (fmt, validate, tflint, trivy, plan, gated apply) | ✅ |
| `security`, `database`, `storage`, `compute` (k3s), `load-balancer` modules | ⏳ |
| App + container pipeline, ArgoCD, monitoring stack | ⏳ |

## Repository layout

```
.github/workflows/terraform.yml   infra pipeline
bootstrap/                        one-time: state bucket + ECR (never destroyed)
modules/<name>/                   reusable modules (main, variables, outputs, versions, README)
environments/{dev,test,prod}/     one root per env: own tfvars, own state key, same modules
scripts/                          credentials refresh, billable-resources check
docs/                             decisions, architecture, test results
```

## Prerequisites

- Terraform >= 1.10, AWS CLI v2, GitHub CLI (`gh`), `make`, optionally `tflint`, `trivy`, `pre-commit`
- An AWS Academy Learner Lab session: copy *AWS Details → AWS CLI* into `~/.aws/credentials` (`[default]`)

## Getting started

```bash
# 1. Once per lab account: create the state bucket and ECR repository
make bootstrap

# 2. Each lab session: push the fresh lab credentials to GitHub Actions
make secrets

# 3. Work
make validate            # offline checks on every root
make plan ENV=dev        # plan against the S3 backend
make up   ENV=dev        # create the platform (timed)
make down ENV=dev        # destroy + verify nothing billable remains  <-- ALWAYS before leaving the lab
```

## Authentication (no secret in the repository)

- **Local:** the AWS CLI reads the lab session credentials from `~/.aws/credentials` (outside the repo).
- **CI:** the same short-lived credentials are stored as GitHub encrypted secrets by `scripts/refresh-gh-secrets.sh`.
  OIDC federation would be used on a real account; Learner Lab forbids it (see ADR-006).

## CI/CD

| Trigger | What happens |
|---|---|
| Pull request | fmt check, validate, tflint, Trivy scan, then plan for dev, test and prod, posted as PR comments |
| Merge to `main` | Plan + automatic apply on **dev** |
| Manual run (`workflow_dispatch`) | plan / apply / destroy on the chosen environment; **test & prod require approval** |

One-time GitHub setup: *Settings → Environments* → create `dev`, `test` (required reviewer) and `prod`
(required reviewer + deployment branch `main`); protect the `main` branch (PR required, checks must pass).

## Costs

The platform is destroyed at the end of each work session; only the state bucket and ECR (cents per month) persist.
Detailed estimate: see `docs/costs.md` (to come).

## Troubleshooting

| Symptom | Fix |
|---|---|
| `ExpiredToken` / `InvalidClientTokenId` | Lab session ended: refresh `~/.aws/credentials`, then `make secrets` |
| `Error acquiring the state lock` | Another run is in progress; otherwise remove the `.tflock` object for that env in the state bucket |
| `Saved plan is stale` in CI apply | State changed after the plan: re-run the workflow to produce a new plan |
| Region access denied | Learner Lab only allows us-east-1 / us-west-2 |

## License

MIT
