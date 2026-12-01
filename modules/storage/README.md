# Module `storage`

Two S3 buckets built with the Learner Lab-safe [`s3-bucket`](../s3-bucket) module (encrypted, private,
TLS-only, lifecycle rules):

| Bucket | Content | Lifecycle |
|---|---|---|
| `<prefix>-logs-<account>` | ALB access logs (`alb/`), Loki log chunks (`loki/`) | expire after `log_retention_days` (30) |
| `<prefix>-backups-<account>` | k3s etcd snapshots (`etcd/`), versioned | expire after `backup_retention_days` (14) |

The logs bucket policy grants `s3:PutObject` on `alb/AWSLogs/<account>/*` to the regional Elastic Load
Balancing account, the only exception to "no access from outside the account" (documented requirement of ALB
access logs). Public access stays fully blocked.

`force_destroy = true` (dev/test) lets the daily `terraform destroy` empty and remove the buckets.

## Inputs

| Name | Default | Description |
|---|---|---|
| `name_prefix` | — | `<project>-<env>` |
| `force_destroy` | `true` | Empty + delete on destroy |
| `log_retention_days` | `30` | Logs expiration |
| `backup_retention_days` | `14` | Backups expiration |

## Outputs

`logs_bucket_name`, `logs_bucket_arn`, `backups_bucket_name`, `backups_bucket_arn`.
