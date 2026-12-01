output "server_instance_id" {
  description = "Instance ID of the k3s server (target of SSM commands)."
  value       = aws_instance.server.id
}

output "server_private_ip" {
  description = "Private IP of the k3s server (Kubernetes API on 6443)."
  value       = aws_instance.server.private_ip
}

output "asg_name" {
  description = "Name of the worker Auto Scaling Group."
  value       = aws_autoscaling_group.workers.name
}

output "launch_template_id" {
  description = "ID of the worker Launch Template."
  value       = aws_launch_template.workers.id
}

output "ami_id" {
  description = "Ubuntu AMI used by the nodes."
  value       = data.aws_ami.ubuntu.id
}

output "token_parameter_name" {
  description = "SSM parameter holding the cluster join token."
  value       = aws_ssm_parameter.k3s_token.name
}
