# Environment composition: every environment calls the SAME modules; only variables differ.
#
#   network ─┬─ security ─┬─ database ──────────┐
#            │            ├─ load-balancer ─────┼─ compute (k3s + ArgoCD)
#   storage ─┴────────────┴─────────────────────┘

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

module "storage" {
  source = "../../modules/storage"

  name_prefix   = local.name_prefix
  force_destroy = local.is_ephemeral
}

module "security" {
  source = "../../modules/security"

  name_prefix     = local.name_prefix
  vpc_id          = module.network.vpc_id
  node_port       = local.node_port
  create_iam_role = var.create_iam_role
  bucket_arns     = [module.storage.logs_bucket_arn, module.storage.backups_bucket_arn]
}

module "database" {
  source = "../../modules/database"

  name_prefix           = local.name_prefix
  db_subnet_ids         = module.network.db_subnet_ids
  db_sg_id              = module.security.db_sg_id
  instance_class        = var.db_instance_class
  multi_az              = var.db_multi_az
  backup_retention_days = var.db_backup_retention_days
  deletion_protection   = !local.is_ephemeral
  skip_final_snapshot   = local.is_ephemeral
}

module "load_balancer" {
  source = "../../modules/load-balancer"

  name_prefix         = local.name_prefix
  vpc_id              = module.network.vpc_id
  public_subnet_ids   = module.network.public_subnet_ids
  alb_sg_id           = module.security.alb_sg_id
  target_port         = local.node_port
  access_logs_bucket  = module.storage.logs_bucket_name
  deletion_protection = !local.is_ephemeral
}

module "compute" {
  source = "../../modules/compute"

  name_prefix           = local.name_prefix
  app_subnet_ids        = module.network.app_subnet_ids
  nodes_sg_id           = module.security.nodes_sg_id
  instance_profile_name = module.security.instance_profile_name
  server_instance_type  = var.server_instance_type
  instance_type         = var.instance_type
  min_size              = var.min_size
  max_size              = var.max_size
  target_group_arns     = [module.load_balancer.target_group_arn]
  node_port             = local.node_port
  k3s_channel           = var.k3s_channel
  backup_bucket         = module.storage.backups_bucket_name
  db_host               = module.database.address
  db_port               = module.database.port
  db_name               = module.database.db_name
  db_secret_arn         = module.database.master_secret_arn
  gitops_repo_url       = var.gitops_repo_url
  gitops_revision       = var.gitops_revision
}
