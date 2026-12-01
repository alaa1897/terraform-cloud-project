data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# =============================================================================
# Security groups — traffic chain required by the brief:
#   Internet --80/443--> ALB --NodePort--> Kubernetes nodes --5432--> RDS
# Each tier only accepts traffic from the security group of the previous tier.
# =============================================================================

# --- ALB ---------------------------------------------------------------------
resource "aws_security_group" "alb" {
  name        = "${var.name_prefix}-alb-sg"
  description = "Public ALB: HTTP(S) from the Internet, forwards only to the nodes NodePort"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-alb-sg" }
}

# The application is public by design: the ALB must accept the Internet.
# trivy:ignore:AVD-AWS-0107
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  for_each = toset(var.allowed_http_cidrs)

  security_group_id = aws_security_group.alb.id
  description       = "HTTP from ${each.value}"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = each.value
}

# trivy:ignore:AVD-AWS-0107
resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  for_each = var.enable_https ? toset(var.allowed_http_cidrs) : toset([])

  security_group_id = aws_security_group.alb.id
  description       = "HTTPS from ${each.value}"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_egress_rule" "alb_to_nodes" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Forward to the Traefik NodePort on the nodes only"
  ip_protocol                  = "tcp"
  from_port                    = var.node_port
  to_port                      = var.node_port
  referenced_security_group_id = aws_security_group.nodes.id
}

# --- Kubernetes nodes (k3s server + workers) ---------------------------------
resource "aws_security_group" "nodes" {
  name        = "${var.name_prefix}-nodes-sg"
  description = "k3s nodes: NodePort from the ALB only, all traffic between nodes"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-nodes-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "nodes_from_alb" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "Web traffic from the ALB security group only"
  ip_protocol                  = "tcp"
  from_port                    = var.node_port
  to_port                      = var.node_port
  referenced_security_group_id = aws_security_group.alb.id
}

# Cluster traffic: API server 6443, kubelet 10250, flannel VXLAN 8472/udp, etcd 2379-2380.
resource "aws_vpc_security_group_ingress_rule" "nodes_intra_cluster" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "Kubernetes cluster traffic between nodes"
  ip_protocol                  = "-1"
  referenced_security_group_id = aws_security_group.nodes.id
}

# Nodes need outbound access (via NAT) for packages, container images and AWS APIs.
# trivy:ignore:AVD-AWS-0104
resource "aws_vpc_security_group_egress_rule" "nodes_all" {
  security_group_id = aws_security_group.nodes.id
  description       = "Outbound via NAT: packages, images, AWS APIs, database"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# NOTE: no SSH (22) rule anywhere. Administrative access goes through AWS SSM Session Manager.

# --- Database ----------------------------------------------------------------
# No egress rule: Terraform removes the default allow-all egress, the DB initiates nothing.
resource "aws_security_group" "db" {
  name        = "${var.name_prefix}-db-sg"
  description = "RDS: PostgreSQL from the nodes security group only"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-db-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_nodes" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the application nodes only"
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
  referenced_security_group_id = aws_security_group.nodes.id
}

# =============================================================================
# IAM — least-privilege node role (regular AWS account only, see variables.tf)
# =============================================================================
locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
}

data "aws_iam_policy_document" "assume_ec2" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "nodes" {
  statement {
    sid       = "ReadClusterJoinToken"
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${local.region}:${local.account_id}:parameter/${var.name_prefix}/*"]
  }

  statement {
    sid       = "ReadRdsManagedSecret"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:rds!db-*"]
  }

  dynamic "statement" {
    for_each = length(var.bucket_arns) > 0 ? [1] : []
    content {
      sid       = "BackupsAndLogsBuckets"
      actions   = ["s3:ListBucket", "s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
      resources = concat(var.bucket_arns, [for b in var.bucket_arns : "${b}/*"])
    }
  }
}

resource "aws_iam_role" "nodes" {
  count = var.create_iam_role ? 1 : 0

  name               = "${var.name_prefix}-nodes-role"
  assume_role_policy = data.aws_iam_policy_document.assume_ec2.json
}

resource "aws_iam_role_policy" "nodes" {
  count = var.create_iam_role ? 1 : 0

  name   = "${var.name_prefix}-nodes-least-privilege"
  role   = aws_iam_role.nodes[0].id
  policy = data.aws_iam_policy_document.nodes.json
}

# SSM Session Manager (admin access without SSH)
resource "aws_iam_role_policy_attachment" "ssm_core" {
  count = var.create_iam_role ? 1 : 0

  role       = aws_iam_role.nodes[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "nodes" {
  count = var.create_iam_role ? 1 : 0

  name = "${var.name_prefix}-nodes-profile"
  role = aws_iam_role.nodes[0].name
}
