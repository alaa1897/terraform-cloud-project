output "dns_name" {
  description = "Public DNS name of the ALB."
  value       = aws_lb.this.dns_name
}

output "url" {
  description = "Public URL of the application."
  value       = "http://${aws_lb.this.dns_name}"
}

output "target_group_arn" {
  description = "Target group the worker Auto Scaling Group registers into."
  value       = aws_lb_target_group.nodes.arn
}

output "alb_arn_suffix" {
  description = "ARN suffix of the ALB (CloudWatch metrics dimension)."
  value       = aws_lb.this.arn_suffix
}

output "target_group_arn_suffix" {
  description = "ARN suffix of the target group (CloudWatch metrics dimension)."
  value       = aws_lb_target_group.nodes.arn_suffix
}
