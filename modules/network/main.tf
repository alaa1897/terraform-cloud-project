data "aws_region" "current" {}

locals {
  # One map entry per subnet, keyed "<tier>-<az>" (e.g. "app-us-east-1a").
  # Keys are stable: adding an AZ never re-creates existing subnets (unlike count).
  subnets = merge(
    { for i, az in var.azs : "public-${az}" => { tier = "public", az = az, cidr = var.public_subnet_cidrs[i] } },
    { for i, az in var.azs : "app-${az}" => { tier = "app", az = az, cidr = var.app_subnet_cidrs[i] } },
    { for i, az in var.azs : "db-${az}" => { tier = "db", az = az, cidr = var.db_subnet_cidrs[i] } },
  )

  # AZs that host a NAT gateway, and which NAT each AZ's app subnet uses.
  nat_azs   = var.nat_gateway_mode == "per_az" ? var.azs : [var.azs[0]]
  nat_by_az = { for az in var.azs : az => var.nat_gateway_mode == "per_az" ? az : var.azs[0] }
}

# -----------------------------------------------------------------------------
# VPC
# -----------------------------------------------------------------------------
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true # required for RDS endpoints and SSM

  tags = { Name = "${var.name_prefix}-vpc" }
}

# Lock down the default security group: nothing should ever use it.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name_prefix}-default-sg-unused" }
}

# -----------------------------------------------------------------------------
# Subnets (public / app / db) x AZs
# -----------------------------------------------------------------------------
resource "aws_subnet" "this" {
  for_each = local.subnets

  vpc_id            = aws_vpc.this.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az

  # Even public subnets do not auto-assign public IPs: only the ALB and NAT (EIP) are exposed.
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.name_prefix}-${each.key}"
    Tier = each.value.tier
  }
}

# -----------------------------------------------------------------------------
# Internet access: IGW for public subnets, NAT for app subnets, nothing for DB
# -----------------------------------------------------------------------------
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name_prefix}-igw" }
}

resource "aws_eip" "nat" {
  for_each = toset(local.nat_azs)

  domain = "vpc"

  tags = { Name = "${var.name_prefix}-nat-eip-${each.key}" }

  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  for_each = toset(local.nat_azs)

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.this["public-${each.key}"].id

  tags = { Name = "${var.name_prefix}-nat-${each.key}" }

  depends_on = [aws_internet_gateway.this]
}

# --- Public route table: default route to the Internet Gateway ---
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name_prefix}-rt-public" }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  for_each = { for k, s in local.subnets : k => s if s.tier == "public" }

  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = aws_route_table.public.id
}

# --- App route tables (one per AZ): default route to a NAT gateway ---
resource "aws_route_table" "app" {
  for_each = toset(var.azs)

  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name_prefix}-rt-app-${each.key}" }
}

resource "aws_route" "app_egress" {
  for_each = toset(var.azs)

  route_table_id         = aws_route_table.app[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[local.nat_by_az[each.key]].id
}

resource "aws_route_table_association" "app" {
  for_each = { for k, s in local.subnets : k => s if s.tier == "app" }

  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = aws_route_table.app[each.value.az].id
}

# --- DB route table: NO default route. The database is fully isolated from the Internet. ---
resource "aws_route_table" "db" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name_prefix}-rt-db-isolated" }
}

resource "aws_route_table_association" "db" {
  for_each = { for k, s in local.subnets : k => s if s.tier == "db" }

  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = aws_route_table.db.id
}

# -----------------------------------------------------------------------------
# S3 gateway endpoint (free): S3 traffic stays on the AWS network and skips NAT charges
# -----------------------------------------------------------------------------
resource "aws_vpc_endpoint" "s3" {
  count = var.enable_s3_gateway_endpoint ? 1 : 0

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = concat([for rt in aws_route_table.app : rt.id], [aws_route_table.db.id])

  tags = { Name = "${var.name_prefix}-vpce-s3" }
}

# -----------------------------------------------------------------------------
# Optional VPC flow logs to S3 (no IAM role needed for the S3 destination)
# -----------------------------------------------------------------------------
resource "aws_flow_log" "this" {
  count = var.flow_logs_bucket_arn == null ? 0 : 1

  vpc_id               = aws_vpc.this.id
  traffic_type         = "ALL"
  log_destination_type = "s3"
  log_destination      = var.flow_logs_bucket_arn

  tags = { Name = "${var.name_prefix}-flow-logs" }
}
