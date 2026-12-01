# Module `security`

Security groups chained tier by tier, plus the IAM identity of the nodes.

```
Internet ──80(/443)──▶ [alb-sg] ──30080──▶ [nodes-sg] ──5432──▶ [db-sg]
                                            ▲   │
                                            └───┘ all traffic between nodes (k3s)
```

| Group | Inbound | Outbound |
|---|---|---|
| `alb-sg` | 80 (and 443 if `enable_https`) from `allowed_http_cidrs` | only the NodePort, only towards `nodes-sg` |
| `nodes-sg` | NodePort **from `alb-sg` only**; all from `nodes-sg` (cluster traffic) | all (via NAT: packages, images, AWS APIs) |
| `db-sg` | 5432 **from `nodes-sg` only** | none |

- **No SSH anywhere.** Administration uses AWS SSM Session Manager (audited, no open port, no key pairs).
- Trivy findings for the public ALB ingress and node egress are suppressed **inline** with a justification
  (`# trivy:ignore:...`), not globally.

## IAM and least privilege

- `create_iam_role = true` (real AWS account): creates a role with only
  `ssm:GetParameter` on `/<prefix>/*` (cluster join token), `secretsmanager:GetSecretValue` on the RDS-managed
  secret, S3 access to the backup/log buckets, and `AmazonSSMManagedInstanceCore` for Session Manager.
- `create_iam_role = false` (**AWS Academy Learner Lab**, default): IAM role creation is forbidden, so the
  pre-existing `LabInstanceProfile` is used. The least-privilege policy is still generated and exposed as
  `nodes_policy_json` to document exactly what the nodes need.

## Inputs

| Name | Default | Description |
|---|---|---|
| `name_prefix` | — | `<project>-<env>` |
| `vpc_id` | — | VPC ID |
| `node_port` | `30080` | Traefik NodePort |
| `db_port` | `5432` | PostgreSQL |
| `allowed_http_cidrs` | `["0.0.0.0/0"]` | Who may reach the ALB |
| `enable_https` | `false` | Open 443 |
| `create_iam_role` | `false` | Create the least-privilege role |
| `existing_instance_profile_name` | `LabInstanceProfile` | Used when not creating |
| `bucket_arns` | `[]` | Buckets the nodes may use |

## Outputs

`alb_sg_id`, `nodes_sg_id`, `db_sg_id`, `instance_profile_name`, `nodes_policy_json`.
