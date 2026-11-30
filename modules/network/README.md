# Module `network`

Three-tier VPC spread over N availability zones (N >= 2):

| Tier | Subnets | Route to Internet | Used by |
|---|---|---|---|
| public | 1 per AZ | Internet Gateway | ALB, NAT gateways |
| app (private) | 1 per AZ | NAT gateway (single or one per AZ) | Kubernetes nodes (k3s server + worker ASG) |
| db (isolated) | 1 per AZ | **none** | RDS subnet group |

Security and cost choices:

- **DB subnets have no default route at all**, so the database cannot reach or be reached from the Internet even if a security group were misconfigured (defense in depth).
- No subnet auto-assigns public IPs; the only public entry points are the ALB and the NAT EIPs.
- The default security group is emptied so nothing can accidentally use it.
- `nat_gateway_mode = "single"` for dev/test (1 NAT, cheaper) vs `"per_az"` for prod (survives an AZ failure).
- A free **S3 gateway endpoint** keeps S3 traffic (Loki chunks, etcd snapshots, logs) off the NAT, which is billed per GB.
- Subnets use `for_each` with stable keys (`app-us-east-1a`), so adding an AZ never re-creates existing subnets.
- Optional VPC flow logs to S3 (`flow_logs_bucket_arn`).

## Example

```hcl
module "network" {
  source = "../../modules/network"

  name_prefix         = "cloud5-dev"
  vpc_cidr            = "10.20.0.0/16"
  azs                 = ["us-east-1a", "us-east-1b"]
  public_subnet_cidrs = ["10.20.1.0/24", "10.20.2.0/24"]
  app_subnet_cidrs    = ["10.20.11.0/24", "10.20.12.0/24"]
  db_subnet_cidrs     = ["10.20.21.0/24", "10.20.22.0/24"]
  nat_gateway_mode    = "single"
}
```

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `name_prefix` | string | — | `<project>-<env>` prefix for names |
| `vpc_cidr` | string | — | VPC CIDR (/20 or larger) |
| `azs` | list(string) | — | At least 2 distinct AZs |
| `public_subnet_cidrs` | list(string) | — | One per AZ |
| `app_subnet_cidrs` | list(string) | — | One per AZ |
| `db_subnet_cidrs` | list(string) | — | One per AZ |
| `nat_gateway_mode` | string | `"single"` | `"single"` or `"per_az"` |
| `enable_s3_gateway_endpoint` | bool | `true` | Free S3 endpoint for private subnets |
| `flow_logs_bucket_arn` | string | `null` | Enables VPC flow logs to this bucket |

## Outputs

| Name | Description |
|---|---|
| `vpc_id` | VPC ID |
| `vpc_cidr` | VPC CIDR |
| `azs` | AZs used |
| `public_subnet_ids` | Public subnets (ordered like `azs`) |
| `app_subnet_ids` | Private app subnets |
| `db_subnet_ids` | Isolated DB subnets |
| `nat_public_ips` | Egress IPs of the cluster |

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
