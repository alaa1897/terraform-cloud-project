output "app_url" {
  description = "Public URL of the application (ALB)."
  value       = module.load_balancer.url
}

output "argocd_url" {
  description = "ArgoCD UI (user admin, password: make argocd-password)."
  value       = "${module.load_balancer.url}/argocd"
}

output "grafana_url" {
  description = "Grafana UI (user admin, password: make grafana-password)."
  value       = "${module.load_balancer.url}/grafana"
}

output "vpc_id" {
  description = "ID of the environment VPC."
  value       = module.network.vpc_id
}

output "subnets" {
  description = "Subnet IDs per tier."
  value = {
    public = module.network.public_subnet_ids
    app    = module.network.app_subnet_ids
    db     = module.network.db_subnet_ids
  }
}

output "nat_public_ips" {
  description = "Egress IPs of the private subnets."
  value       = module.network.nat_public_ips
}

output "k3s_server_instance_id" {
  description = "Instance ID of the k3s server (used by scripts/k3s-exec.sh through SSM)."
  value       = module.compute.server_instance_id
}

output "workers_asg_name" {
  description = "Auto Scaling Group of the worker nodes."
  value       = module.compute.asg_name
}

output "db_endpoint" {
  description = "RDS endpoint (private, not reachable from the Internet)."
  value       = "${module.database.address}:${module.database.port}"
}

output "db_identifier" {
  description = "RDS instance identifier."
  value       = module.database.identifier
}

output "buckets" {
  description = "Logs and backups buckets."
  value = {
    logs    = module.storage.logs_bucket_name
    backups = module.storage.backups_bucket_name
  }
}
