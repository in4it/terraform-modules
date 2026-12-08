# aws-backups

Cross-account + cross-region AWS Backup with an AWS Backup delegated administrator.
An org `BACKUP_POLICY` creates a backup plan in each target account (resources selected by tag),
and every backup is copied in the same copy action to a vault in the central backup account, in another region.

Apply the module once per account, enabling the part that account runs:

| Flag | Account | Creates |
|---|---|---|
| `create_management_resources` | org management | org backup settings (both regions), delegated admin registration, org resource policy, optionally `aws_organizations_organization` |
| `create_member_resources` | every backed-up account | source vault + KMS key, backup IAM role |
| `create_delegated_admin_resources` | central backup account | copy vault + KMS key + vault policy, RDS service-linked role, org `BACKUP_POLICY` + attachments |

Apply order: management (and members) first, then the delegated admin.

## Usage

```hcl
module "aws_backups" {
  source = "github.com/in4it/terraform-modules//modules/aws-backups"
  providers = {
    aws      = aws         # primary region (source vaults, plan region)
    aws.copy = aws.backups # copy region
  }

  create_management_resources      = var.env == "prod"
  create_member_resources          = var.env == "prod"
  create_delegated_admin_resources = var.env == "backup"
  manage_organization              = true

  delegated_admin_account_id = "222222222222"
  source_account_ids         = ["111111111111"]
  policy_target_ids          = ["111111111111"]

  source_vault_name = "prod-rds"
  copy_vault_name   = "prod-rds-copy"
  policy_name       = "prod-rds-backup"
  plan_name         = "prod-rds"
  plan_regions      = ["eu-west-1"]
}
```

## `manage_organization`

`aws_organizations_organization` lists are authoritative: the module merges the current trusted
services / policy types with `backup.amazonaws.com` and `BACKUP_POLICY`, and sets `prevent_destroy`.
The organization already exists, so it must be imported. Import blocks are only allowed in the root module:

```hcl
import {
  for_each = var.env == "prod" ? toset(["org"]) : toset([])
  to       = module.aws_backups.aws_organizations_organization.this[0]
  id       = "o-xxxxxxxxxx"
}
```

With `manage_organization = false`, enable trusted access for `backup.amazonaws.com` and the
`BACKUP_POLICY` policy type outside the module (Terraform elsewhere or the CLI) before applying.

## Notes

- Vault KMS keys can't be changed after the vault exists; both vaults use a customer managed key.
- Encrypted sources (e.g. RDS) must use a customer managed key that the backup account can use.
- The policy plan shows up read-only in each member account; change it through this module.
