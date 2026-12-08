# Copies land as RDS snapshots here, which needs the RDS service-linked role.
# AWS Backup's own SLR isn't allowed to create it (AccessDenied on iam:CreateServiceLinkedRole).
resource "aws_iam_service_linked_role" "rds" {
  count            = var.create_delegated_admin_resources && var.create_rds_service_linked_role ? 1 : 0
  aws_service_name = "rds.amazonaws.com"
}

# CMK (not aws/backup) because AWS-managed keys can't be used cross-account.
resource "aws_kms_key" "copy" {
  count               = var.create_delegated_admin_resources ? 1 : 0
  provider            = aws.copy
  description         = "AWS Backup vault ${var.copy_vault_name}"
  enable_key_rotation = true
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdmin"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.delegated_admin_account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "AllowSourceAccountCopies"
        Effect    = "Allow"
        Principal = { AWS = [for id in var.source_account_ids : "arn:aws:iam::${id}:root"] }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey",
          "kms:CreateGrant",
        ]
        Resource = "*"
      },
    ]
  })
}

resource "aws_kms_alias" "copy" {
  count         = var.create_delegated_admin_resources ? 1 : 0
  provider      = aws.copy
  name          = "alias/backup-${var.copy_vault_name}"
  target_key_id = aws_kms_key.copy[0].key_id
}

resource "aws_backup_vault" "copy" {
  count       = var.create_delegated_admin_resources ? 1 : 0
  provider    = aws.copy
  name        = var.copy_vault_name
  kms_key_arn = aws_kms_key.copy[0].arn
}

resource "aws_backup_vault_policy" "copy" {
  count             = var.create_delegated_admin_resources ? 1 : 0
  provider          = aws.copy
  backup_vault_name = aws_backup_vault.copy[0].name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowSourceAccountCopies"
      Effect    = "Allow"
      Principal = { AWS = [for id in var.source_account_ids : "arn:aws:iam::${id}:root"] }
      Action    = "backup:CopyIntoBackupVault"
      Resource  = "*"
    }]
  })
}

# Org policy values are strings ("7", "60") in the Organizations policy syntax.
resource "aws_organizations_policy" "this" {
  count = var.create_delegated_admin_resources ? 1 : 0
  name  = var.policy_name
  type  = "BACKUP_POLICY"
  content = jsonencode({
    plans = {
      (var.plan_name) = {
        regions = { "@@assign" = var.plan_regions }
        rules = {
          (var.rule_name) = {
            schedule_expression            = { "@@assign" = var.schedule_expression }
            start_backup_window_minutes    = { "@@assign" = tostring(var.start_backup_window_minutes) }
            complete_backup_window_minutes = { "@@assign" = tostring(var.complete_backup_window_minutes) }
            target_backup_vault_name       = { "@@assign" = var.source_vault_name }
            lifecycle                      = { delete_after_days = { "@@assign" = tostring(var.retention_days) } }
            copy_actions = {
              (aws_backup_vault.copy[0].arn) = {
                target_backup_vault_arn = { "@@assign" = aws_backup_vault.copy[0].arn }
                lifecycle               = { delete_after_days = { "@@assign" = tostring(var.copy_retention_days) } }
              }
            }
          }
        }
        selections = {
          tags = {
            (var.plan_name) = {
              iam_role_arn = { "@@assign" = "arn:aws:iam::$account:role/${var.backup_role_name}" }
              tag_key      = { "@@assign" = var.selection_tag_key }
              tag_value    = { "@@assign" = [var.selection_tag_value] }
            }
          }
        }
      }
    }
  })
}

resource "aws_organizations_policy_attachment" "this" {
  for_each  = var.create_delegated_admin_resources ? var.policy_target_ids : toset([])
  policy_id = aws_organizations_policy.this[0].id
  target_id = each.value
}
