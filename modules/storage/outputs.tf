output "logs_bucket_name" {
  description = "Bucket for ALB access logs (alb/) and Loki chunks (loki/)."
  value       = module.logs_bucket.bucket_name
}

output "logs_bucket_arn" {
  description = "ARN of the logs bucket."
  value       = module.logs_bucket.bucket_arn
}

output "backups_bucket_name" {
  description = "Bucket for k3s etcd snapshots (etcd/)."
  value       = module.backups_bucket.bucket_name
}

output "backups_bucket_arn" {
  description = "ARN of the backups bucket."
  value       = module.backups_bucket.bucket_arn
}
