output "bucket_name" {
  description = "Name of the bucket. Available only once the bucket policy is in place (consumers such as ALB access logs validate it)."
  value       = terraform_data.bucket.output.name

  depends_on = [aws_s3_bucket_policy.this]
}

output "bucket_arn" {
  description = "ARN of the bucket."
  value       = local.bucket_arn
}
