output "bucket_name" {
  description = "Name of the bucket (available once the bucket exists)."
  value       = terraform_data.bucket.output.name
}

output "bucket_arn" {
  description = "ARN of the bucket."
  value       = local.bucket_arn
}
