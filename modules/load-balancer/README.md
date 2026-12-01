# Module `load-balancer`

Internet-facing Application Load Balancer in the public subnets of both AZs.

- **Listener** HTTP :80 → target group `tg-nodes`.
- **Target group**: the worker nodes (instances registered automatically by the Auto Scaling Group) on the Traefik
  NodePort `30080`. Traefik (the k3s ingress controller) then routes by path: `/` → app, `/argocd`, `/grafana`.
- **Health check** `GET /healthz` every 10 s, 2 failures = unhealthy: a dead node leaves the rotation in ~20 s.
  Deregistration delay 30 s (connection draining when the ASG removes an instance).
- `drop_invalid_header_fields` (HTTP desync protection), access logs to the logs bucket (`alb/`).
- HTTPS is not enabled because it needs a certificate for a domain we control (ACM). In production: ACM
  certificate + HTTPS listener + HTTP→HTTPS redirect (documented exception, `trivy:ignore:AVD-AWS-0054`).

## Inputs

| Name | Default | Description |
|---|---|---|
| `name_prefix` | — | ≤ 20 chars |
| `vpc_id` | — | VPC |
| `public_subnet_ids` | — | ≥ 2 public subnets |
| `alb_sg_id` | — | ALB security group |
| `target_port` | `30080` | Traefik NodePort |
| `health_check_path` | `/healthz` | |
| `access_logs_bucket` | `null` | Enables access logs |
| `deletion_protection` | `false` | |

## Outputs

`dns_name`, `url`, `target_group_arn`, `alb_arn_suffix`, `target_group_arn_suffix`.
