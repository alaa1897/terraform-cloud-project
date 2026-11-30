# Environment composition: every environment calls the SAME modules; only variables differ.
# Modules are added here progressively: network -> security -> database -> storage -> compute -> load-balancer.

module "network" {
  source = "../../modules/network"

  name_prefix         = local.name_prefix
  vpc_cidr            = var.vpc_cidr
  azs                 = var.azs
  public_subnet_cidrs = local.public_subnet_cidrs
  app_subnet_cidrs    = local.app_subnet_cidrs
  db_subnet_cidrs     = local.db_subnet_cidrs
  nat_gateway_mode    = var.nat_gateway_mode
}
