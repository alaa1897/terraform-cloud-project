# Module `compute`

Self-managed Kubernetes (**k3s**, CNCF-certified) on EC2, in the private application subnets.

| Resource | Role |
|---|---|
| `aws_instance.server` | k3s server: API server, embedded etcd, scheduler, ArgoCD. Subnet of AZ A. |
| `aws_launch_template.workers` | Ubuntu 24.04, IMDSv2 only, encrypted gp3 root, instance profile, agent bootstrap script |
| `aws_autoscaling_group.workers` | min 2 workers spread over both AZs, registered in the ALB target group, rolling instance refresh |
| `aws_autoscaling_policy.cpu_target` | target tracking: keeps average CPU ≈ 60 % |
| `aws_ssm_parameter.k3s_token` | cluster join token (SecureString), read by the nodes at boot |

## Boot sequence

**Server** (`templates/server.sh.tftpl`): reads the token from SSM, configures k3s (embedded etcd, etcd snapshots
every 6 h to the backups bucket, zone label, fast dead-node detection), exposes Traefik on NodePort 30080,
installs **ArgoCD** through the k3s Helm controller, creates the `app/db-credentials` secret from the
RDS-managed Secrets Manager secret, then applies the ArgoCD **root application**. From that point everything
in the cluster comes from Git (`gitops/`). A cron job deletes Kubernetes nodes whose EC2 instance was
terminated by the ASG.

**Workers** (`templates/agent.sh.tftpl`): read the token, wait for the API server, join the cluster. Any
instance launched by the ASG (scale-out or replacement) therefore joins on its own: this is what makes the
platform self-healing.

## Design notes

- The server is a single instance (cost); a production cluster would run 3 servers (embedded etcd HA).
- ASG health checks are `EC2`: the ALB health check already removes a bad node from the rotation in ~20 s,
  while `ELB` health checks would terminate nodes of a fresh cluster before ArgoCD has deployed the app.
- `desired_capacity` is ignored after creation so manual scaling tests are not reverted by the next apply.
- No SSH key pair: administration through SSM Session Manager / `aws ssm send-command`.

## Inputs (main)

| Name | Default | Description |
|---|---|---|
| `instance_type` / `server_instance_type` | `t3.medium` | Node sizes |
| `min_size` / `max_size` / `desired_capacity` | `2` / `4` / `null` | Worker group size |
| `cpu_target_percent` | `60` | Scaling target |
| `k3s_channel` | `stable` | k3s release channel |
| `target_group_arns` | — | ALB target group(s) |
| `backup_bucket` | — | etcd snapshots |
| `db_host`, `db_port`, `db_name`, `db_secret_arn` | — | Database connection |
| `gitops_repo_url`, `gitops_revision`, `gitops_path` | — / `main` / `gitops/apps` | ArgoCD source |

## Outputs

`server_instance_id`, `server_private_ip`, `asg_name`, `launch_template_id`, `ami_id`, `token_parameter_name`.
