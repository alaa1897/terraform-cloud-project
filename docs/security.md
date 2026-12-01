# Security

## Network

| Control | Implementation |
|---|---|
| Three network tiers | public (ALB, NAT) / private app (nodes) / isolated DB (no route to the Internet at all) |
| Chained security groups | Internet → `alb-sg` (80) → `nodes-sg` (30080 from `alb-sg` only) → `db-sg` (5432 from `nodes-sg` only) |
| No public IPs on instances | `map_public_ip_on_launch = false`; nodes only reach the Internet through NAT |
| No SSH | no port 22, no key pairs; administration through AWS SSM (audited) — `make k3s CMD=...` |
| Default security group emptied | nothing can accidentally use it |
| ALB hardening | `drop_invalid_header_fields` (request smuggling), access logs to S3 |

## Identity and secrets

| Secret | Where it lives | Who reads it |
|---|---|---|
| RDS master password | AWS Secrets Manager, generated and rotated by RDS (`manage_master_user_password`) | k3s server at boot → Kubernetes secret `app/db-credentials` |
| k3s cluster join token | SSM Parameter Store SecureString (random 48 chars) | nodes at boot (instance profile) |
| ArgoCD / Grafana admin passwords | Kubernetes secrets, generated at install | `make argocd-password` / `make grafana-password` via SSM |
| AWS credentials (CI) | GitHub encrypted secrets, short-lived lab session credentials | GitHub Actions |
| Terraform state | S3, AES-256, versioned, TLS-only policy, public access blocked | Terraform |

Nothing secret is committed: `.gitignore` excludes state, plans, `*.secret.tfvars`, kubeconfigs and keys;
pre-commit hooks `detect-aws-credentials` and `detect-private-key` block accidental commits.

**Least privilege.** On a regular AWS account, `create_iam_role = true` creates a node role limited to:
`ssm:GetParameter` on `/<prefix>/*`, `secretsmanager:GetSecretValue` on `rds!db-*`, S3 on the two buckets,
and `AmazonSSMManagedInstanceCore`. AWS Academy Learner Lab forbids creating IAM roles, so the pre-existing
`LabInstanceProfile` is used instead and the least-privilege policy is kept in code
(`module.security.nodes_policy_json`) — a documented limitation of the lab, not of the design.

**CI identity.** The target design is GitHub OIDC federation (no stored keys). Learner Lab forbids creating the
OIDC provider and role, so short-lived session credentials are stored as encrypted secrets; they expire with the
lab session (≤ 4 h), which bounds the impact of a leak.

## Data

- RDS: `publicly_accessible = false`, storage encrypted, `rds.force_ssl = 1`, IAM auth enabled, automated
  backups, deletion protection and Multi-AZ in prod.
- EBS root volumes encrypted (gp3), IMDSv2 required on every instance.
- S3: encryption, public access block, ACLs disabled, TLS-only policy, lifecycle expiration.

## Workloads (Kubernetes)

- Container runs as non-root (uid 10001), read-only root filesystem, no privilege escalation, all Linux
  capabilities dropped, seccomp `RuntimeDefault`, no service-account token mounted, CPU/memory limits.
- Image scanned by Trivy in CI (pipeline fails on fixable CRITICAL vulnerabilities).
- ArgoCD `selfHeal`: manual changes in the cluster are reverted to the reviewed Git state.

## Supply chain and change control

- Every infrastructure change goes through a PR: fmt, validate, tflint, **Trivy IaC scan** (fails on HIGH/CRITICAL).
- The plan is published on the PR; the apply uses exactly the reviewed plan file.
- test and prod deployments require a manual approval (GitHub Environments); prod only from `main`.
- Accepted risks are explicit and justified next to the code (`# trivy:ignore:<id>` comments, `.trivyignore`):

| Finding | Why accepted |
|---|---|
| Public ALB / ingress from 0.0.0.0/0 | the application is a public website |
| HTTP listener (no HTTPS) | HTTPS needs a domain + ACM certificate, not available in the lab; production step documented |
| Node egress to 0.0.0.0/0 | packages, container images, AWS APIs through NAT |
| S3 SSE-S3 instead of KMS CMK | CMK key policies cannot be managed in Learner Lab |

## Production hardening (next steps)

HTTPS with ACM + HTTP→HTTPS redirect, AWS WAF on the ALB, GitHub OIDC, dedicated least-privilege IAM role,
3 k3s servers (HA control plane), External Secrets Operator for automatic secret rotation, VPC flow logs,
GuardDuty.
