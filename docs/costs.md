# Cost estimate

Approximate **on-demand prices, us-east-1**, to be checked with the
[AWS Pricing Calculator](https://calculator.aws/) before any real budget decision.

## dev environment (as deployed)

| Resource | Qty | Unit price (approx.) | Per hour | Per month (730 h) |
|---|---|---|---|---|
| EC2 t3.medium (k3s server + 2 workers) | 3 | $0.0416 /h | $0.125 | $91.10 |
| EBS gp3 30 GiB | 3 | $0.08 /GiB-month | $0.010 | $7.20 |
| NAT gateway | 1 | $0.045 /h + $0.045 /GB | $0.045 | $32.85 + data |
| Application Load Balancer | 1 | $0.0225 /h + LCU | $0.025 | ≈ $18 |
| RDS db.t3.micro PostgreSQL, 20 GiB gp3 | 1 | $0.018 /h + $0.115 /GiB-month | $0.021 | ≈ $15.40 |
| Secrets Manager (RDS secret) | 1 | $0.40 /month | — | $0.40 |
| S3 (state, logs, backups), SSM Parameter Store standard | — | negligible | — | < $1 |
| **Total** | | | **≈ $0.23 /h** | **≈ $165 /month** |

## How the project stays within the ~$50 Learner Lab budget

The environment is **destroyed at the end of every work session** (`make down`) and recreated in ≈ 15–20 min
(`make up`). Only the state bucket and ECR repository are permanent (cents per month).

| Usage pattern | Cost |
|---|---|
| dev running 24/7 for one week | ≈ $39 |
| dev running 6 h/day for one week (actual) | ≈ $10 |
| One full test + demo session (3 h) | ≈ $0.70 |

## prod sizing (not deployed permanently)

Differences: NAT per AZ (2), RDS db.t3.small Multi-AZ, backups 7 days, up to 6 workers.
Roughly **$230–300 /month** at the minimum size, mostly EC2 and Multi-AZ RDS.

## Cost levers

- **NAT gateway** is the biggest fixed network cost: single NAT outside prod; the free S3 gateway endpoint keeps
  S3 traffic (logs, Loki, etcd snapshots) off the NAT data charge.
- **k3s instead of EKS** saves the EKS control plane fee ($0.10/h ≈ $73/month).
- Savings Plans / Reserved Instances (≈ −30–60 %) and Graviton (t4g) for a long-lived prod.
- Log retention (30 days) and backup retention (14 days) lifecycle rules cap S3 growth.
