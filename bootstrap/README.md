# Bootstrap layer

Creates the long-lived resources that must exist **before** the environments and must
**survive** the daily `make down`:

| Resource | Why it is permanent |
|---|---|
| S3 bucket `<project>-tfstate-<account_id>` | Remote state for dev/test/prod (versioned, encrypted, TLS-only, public access blocked, `prevent_destroy`) |
| ECR repository `<project>-app` | Application images built by CI (immutable tags, scan on push, lifecycle keeps last 20) |

Locking uses S3-native lock files (`use_lockfile = true`, Terraform >= 1.10), so no DynamoDB table is needed.

## Usage (once per Learner Lab account)

```bash
make bootstrap          # = terraform -chdir=bootstrap init && apply
terraform -chdir=bootstrap output
```

The bootstrap state is local (`bootstrap/terraform.tfstate`, git-ignored): it cannot live in a bucket
that does not exist yet. Keep that file safe; if lost, re-import the two resources with `terraform import`.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
