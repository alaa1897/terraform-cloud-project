# Architecture & design decisions (ADR log)

Short records of every significant choice, its reason and its trade-off. Reuse them in the report.

## ADR-001 — Self-managed Kubernetes (k3s) on EC2 instead of EKS
- **Context:** AWS Academy Learner Lab forbids creating IAM roles; EKS needs cluster/node roles, IRSA and the
  AWS Load Balancer Controller (all IAM-dependent). The EKS control plane also costs about $0.10/h.
- **Decision:** k3s (CNCF-certified Kubernetes) on EC2: 1 server + workers in a Launch Template / Auto Scaling Group.
- **Consequences:** + no IAM dependency, cheaper, cluster bootstrap fully understood and automated.
  − we operate the control plane ourselves; a single server is a SPOF (prod answer: 3 servers with embedded etcd).

## ADR-002 — Region us-east-1
- Learner Lab only allows us-east-1 and us-west-2. Enforced by a `validation` block on `aws_region`.

## ADR-003 — Remote state in S3 with native locking, bootstrap kept local
- S3 bucket with versioning, AES-256 encryption, public access block, TLS-only policy, `prevent_destroy`.
- `use_lockfile = true` (Terraform >= 1.10) replaces the DynamoDB lock table: one fewer resource to manage.
- One state key per environment (`dev/`, `test/`, `prod/`).
- The bootstrap layer itself uses local state (the bucket cannot store its own creation state).

## ADR-004 — Ephemeral environments: destroy at the end of every session
- Budget: ~$50 of Learner Lab credit. Running 24/7 ≈ $45/week; destroying after each session ≈ $10–15/week.
- Only the state bucket and ECR repository are permanent (bootstrap). Everything else is recreated by `make up`.
- Resources are configured to be destroyable on the first try (`skip_final_snapshot`, `force_destroy`,
  `recovery_window_in_days = 0` outside prod).
- Side benefit: the platform is rebuilt from zero every day, proving reproducibility.

## ADR-005 — Three-tier network with an isolated DB tier
- Public (ALB, NAT) / app (k8s nodes, egress via NAT) / db (**no default route**).
- NAT: `single` in dev/test (cost), `per_az` in prod (resilience to an AZ failure).
- Free S3 gateway endpoint so S3 traffic (logs, Loki, etcd snapshots) skips NAT data charges.
- Different non-overlapping /16 per environment (10.20 / 10.30 / 10.40) to allow future peering.

## ADR-006 — CI credentials without OIDC
- **Ideal:** GitHub OIDC → `sts:AssumeRoleWithWebIdentity` on a least-privilege role (no stored keys).
- **Constraint:** impossible in Learner Lab (no IAM role/provider creation).
- **Decision:** short-lived lab session credentials stored as GitHub encrypted secrets, refreshed each session by
  `scripts/refresh-gh-secrets.sh` (values piped via stdin, never echoed; GitHub masks them in logs).
  They expire automatically at the end of the lab session, which limits the impact of a leak.

## ADR-007 — Plan once, review, apply exactly that plan
- The plan is produced in CI, published (job summary + PR comment + artifact) and the apply job applies the
  **saved plan file** after approval. If the state changed in between, Terraform rejects the stale plan.
- Approvals via GitHub Environments: dev automatic, test and prod require a reviewer, prod limited to `main`.

## ADR-008 — Non-sensitive tfvars are committed
- Each environment's `terraform.tfvars` holds sizing only (CIDR, AZs, NAT mode...) so CI can plan.
- Secrets never go in tfvars: the RDS master password will be generated and stored by AWS Secrets Manager
  (`manage_master_user_password`). `*.secret.tfvars` is git-ignored as a safety net.

## ADR-009 — Security scanning with documented exceptions
- Trivy scans all Terraform code on every PR and fails on HIGH/CRITICAL findings.
- Accepted risks are listed in `.trivyignore`, each with a justification (e.g. SSE-S3 instead of a KMS CMK).

## ADR-010 — S3 buckets created via AWS CLI (Learner Lab SCP workaround)
- **Problem:** the Learner Lab Service Control Policy explicitly denies `s3:GetBucketObjectLockConfiguration`.
  The `aws_s3_bucket` resource calls it on every read, so bucket creation fails with 403 (the bucket is created
  but Terraform cannot read it back).
- **Decision:** reusable module `modules/s3-bucket`: the bucket is created by `aws s3api create-bucket` inside a
  `terraform_data` resource (idempotent), and all settings (versioning, encryption, public access block, ownership,
  TLS-only policy, lifecycle) use the dedicated resources, which never call the denied API.
  Destroy empties and deletes the bucket only when `force_destroy = true` (never for the state bucket).
- **Migration:** a `removed { lifecycle { destroy = false } }` block forgot the broken resource without deleting the bucket.
- **Trade-off:** requires the AWS CLI where Terraform runs; bucket drift on the bucket object itself is not detected.
  On a regular AWS account the module would use `aws_s3_bucket` directly.

## ADR-011 — Application images on GitHub Container Registry
- Pulling from private ECR requires renewing a 12-hour token on every node; Learner Lab credentials also expire
  every 4 hours, which would make the app pipeline fail outside lab sessions.
- **Decision:** public GHCR image, pushed with the workflow's own `GITHUB_TOKEN`. The ECR repository created by the
  bootstrap remains available for private images (would need an ECR credential provider on the nodes).

## ADR-012 — Traefik (bundled with k3s) as ingress controller
- Ships with k3s, configured declaratively (`HelmChartConfig`): NodePort 30080 for the ALB, 2 replicas spread over
  nodes, 2 s dial timeout + retry middleware so a dead pod is skipped transparently during a node failure.
- ingress-nginx was not chosen (extra component; the Kubernetes project announced its retirement).

## ADR-013 — ALB reaches the nodes through a NodePort (no AWS Load Balancer Controller)
- The AWS Load Balancer Controller needs its own IAM role (IRSA), impossible in Learner Lab.
- **Decision:** Terraform owns the ALB and target group; the worker ASG registers its instances in the target
  group; Traefik listens on a fixed NodePort. Nothing in AWS is created by Kubernetes, so `terraform destroy`
  leaves nothing behind.

## ADR-014 — ASG health checks of type EC2 (not ELB)
- On a fresh cluster the app is deployed by ArgoCD several minutes after the nodes boot; ELB health checks would
  terminate nodes in a loop before that. The ALB health check still removes a failing node from the rotation in
  ~20 s, and EC2 health checks replace stopped/impaired instances.

## ADR-015 — GitOps with ArgoCD (app-of-apps)
- Terraform installs ArgoCD and applies one root Application; everything else in the cluster comes from `gitops/`.
- CI never holds cluster credentials. A deployment is a Git commit (image tag), rollbacks are `git revert`.
- `selfHeal` reverts manual changes, `prune` removes what is deleted from Git.

## ADR-016 — Observability: Prometheus + Grafana + Loki (S3) + Alloy
- kube-prometheus-stack for metrics and alerts (app replicas, node not ready, database down), Grafana dashboard
  as code (ConfigMap), Loki single-binary storing chunks in the S3 logs bucket (credentials from the instance
  profile via IMDSv2, hop limit 2), Grafana Alloy (successor of Promtail/Grafana Agent) collecting pod logs.
- Logs of a pod survive its node: they are already in Loki/S3 when the node dies.
- Limits: Prometheus data on node-local storage (1-day retention), lost if that node dies — acceptable for an
  ephemeral environment; production would use EBS-backed volumes or a remote-write backend.
