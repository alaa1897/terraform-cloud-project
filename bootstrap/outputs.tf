output "state_bucket_name" {
  description = "Name of the S3 bucket holding Terraform state. Pass it to `terraform init -backend-config=\"bucket=...\"`."
  value       = module.state_bucket.bucket_name
}

output "ecr_repository_urls" {
  description = "Map of ECR repository name => URL, used by the app CI pipeline to push images."
  value       = { for k, repo in aws_ecr_repository.app : k => repo.repository_url }
}

output "aws_account_id" {
  description = "AWS account ID of the current Learner Lab."
  value       = data.aws_caller_identity.current.account_id
}
