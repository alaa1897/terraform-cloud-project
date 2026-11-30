locals {
  # Naming convention: <project>-<environment>-<resource>
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "Terraform"
  }

  # Subnet plan derived from the VPC CIDR (matches the brief for 10.20.0.0/16):
  #   public 10.20.1.0/24, 10.20.2.0/24 | app 10.20.11.0/24, 10.20.12.0/24 | db 10.20.21.0/24, 10.20.22.0/24
  public_subnet_cidrs = [for i, _ in var.azs : cidrsubnet(var.vpc_cidr, 8, 1 + i)]
  app_subnet_cidrs    = [for i, _ in var.azs : cidrsubnet(var.vpc_cidr, 8, 11 + i)]
  db_subnet_cidrs     = [for i, _ in var.azs : cidrsubnet(var.vpc_cidr, 8, 21 + i)]
}
