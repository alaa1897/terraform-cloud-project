# Module `database`

PostgreSQL on Amazon RDS, in the isolated DB subnets.

- **Not reachable from the Internet** on three levels: `publicly_accessible = false`, subnets with no route to
  the Internet, and a security group that accepts 5432 from the nodes security group only.
- **No password anywhere in the code or state**: `manage_master_user_password = true` makes RDS generate the
  password and keep it in AWS Secrets Manager. The k3s server reads it at boot (instance profile) and creates
  the Kubernetes secret `app/db-credentials`.
- Encryption at rest (`storage_encrypted`), TLS enforced (`rds.force_ssl = 1`), connections logged.
- Per-environment behaviour through variables: `multi_az` and `deletion_protection` in prod,
  `skip_final_snapshot` in dev/test so the daily destroy succeeds.

## Inputs

| Name | Default | Description |
|---|---|---|
| `name_prefix` | — | `<project>-<env>` |
| `db_subnet_ids` | — | ≥ 2 isolated subnets |
| `db_sg_id` | — | DB security group |
| `instance_class` | `db.t3.micro` | RDS class |
| `engine_version` | `16` | PostgreSQL major |
| `allocated_storage` / `max_allocated_storage` | `20` / `50` | GiB, gp3 with autoscaling |
| `db_name` / `master_username` | `appdb` / `appadmin` | |
| `multi_az` | `false` | Standby in another AZ |
| `backup_retention_days` | `1` | Automated backups |
| `deletion_protection` | `false` | |
| `skip_final_snapshot` | `true` | |

## Outputs

`address`, `port`, `db_name`, `master_secret_arn`, `identifier`.
