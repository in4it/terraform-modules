data "aws_organizations_organization" "this" {
  count = var.create_management_resources ? 1 : 0
}

# Principals/policy types are authoritative lists: merge the current values with
# what AWS Backup needs so nothing already enabled gets dropped.
resource "aws_organizations_organization" "this" {
  count       = var.create_management_resources && var.manage_organization ? 1 : 0
  feature_set = "ALL"
  aws_service_access_principals = setunion(
    data.aws_organizations_organization.this[0].aws_service_access_principals,
    ["backup.amazonaws.com"],
  )
  enabled_policy_types = setunion(
    data.aws_organizations_organization.this[0].enabled_policy_types,
    ["BACKUP_POLICY"],
  )

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_backup_global_settings" "this" {
  count           = var.create_management_resources ? 1 : 0
  global_settings = var.global_settings

  depends_on = [aws_organizations_organization.this]
}

resource "aws_backup_global_settings" "copy_region" {
  count           = var.create_management_resources ? 1 : 0
  provider        = aws.copy
  global_settings = var.global_settings

  depends_on = [aws_organizations_organization.this]
}

resource "aws_organizations_delegated_administrator" "this" {
  count             = var.create_management_resources ? 1 : 0
  account_id        = var.delegated_admin_account_id
  service_principal = "backup.amazonaws.com"

  depends_on = [aws_backup_global_settings.this]
}

# Lets the delegated admin create/attach BACKUP_POLICY org policies.
# Only one resource policy exists per org: if one already exists, import and merge.
resource "aws_organizations_resource_policy" "this" {
  count = var.create_management_resources ? 1 : 0
  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowBackupPoliciesCreation"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.delegated_admin_account_id}:root" }
        Action    = "organizations:CreatePolicy"
        Resource  = "*"
        Condition = { StringEquals = { "organizations:PolicyType" = "BACKUP_POLICY" } }
      },
      {
        Sid       = "AllowBackupPoliciesManagement"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.delegated_admin_account_id}:root" }
        Action = [
          "organizations:DescribePolicy",
          "organizations:UpdatePolicy",
          "organizations:DeletePolicy",
          "organizations:AttachPolicy",
          "organizations:DetachPolicy",
        ]
        Resource = [
          "arn:aws:organizations::${local.mgmt_id}:policy/${local.org_id}/backup_policy/*",
          "arn:aws:organizations::${local.mgmt_id}:account/${local.org_id}/*",
          "arn:aws:organizations::${local.mgmt_id}:ou/${local.org_id}/*",
          "arn:aws:organizations::${local.mgmt_id}:root/${local.org_id}/${data.aws_organizations_organization.this[0].roots[0].id}",
        ]
      },
      {
        Sid       = "AllowOrganizationRead"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.delegated_admin_account_id}:root" }
        Action    = ["organizations:Describe*", "organizations:List*"]
        Resource  = "*"
      },
    ]
  })

  depends_on = [aws_organizations_delegated_administrator.this]
}

locals {
  org_id  = one(data.aws_organizations_organization.this[*].id)
  mgmt_id = one(data.aws_organizations_organization.this[*].master_account_id)
}
