output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC."
  value       = aws_vpc.this.cidr_block
}

output "azs" {
  description = "Availability zones used, in order."
  value       = var.azs
}

output "public_subnet_ids" {
  description = "Public subnet IDs, ordered like azs (for the ALB)."
  value       = [for az in var.azs : aws_subnet.this["public-${az}"].id]
}

output "app_subnet_ids" {
  description = "Private application subnet IDs, ordered like azs (for the Kubernetes nodes / ASG)."
  value       = [for az in var.azs : aws_subnet.this["app-${az}"].id]
}

output "db_subnet_ids" {
  description = "Isolated database subnet IDs, ordered like azs (for the RDS subnet group)."
  value       = [for az in var.azs : aws_subnet.this["db-${az}"].id]
}

output "nat_public_ips" {
  description = "Public IPs of the NAT gateways (the source IPs of all outbound traffic from the nodes)."
  value       = [for eip in aws_eip.nat : eip.public_ip]
}
