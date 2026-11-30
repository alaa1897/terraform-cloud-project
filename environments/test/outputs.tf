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
