output "alb_sg_id" {
  description = "Security group of the ALB."
  value       = aws_security_group.alb.id
}

output "nodes_sg_id" {
  description = "Security group of the Kubernetes nodes."
  value       = aws_security_group.nodes.id
}

output "db_sg_id" {
  description = "Security group of the RDS instance."
  value       = aws_security_group.db.id
}

output "instance_profile_name" {
  description = "Instance profile to attach to the nodes (created or existing)."
  value       = var.create_iam_role ? aws_iam_instance_profile.nodes[0].name : var.existing_instance_profile_name
}

output "nodes_policy_json" {
  description = "Least-privilege policy document the nodes need (documentation / review)."
  value       = data.aws_iam_policy_document.nodes.json
}
