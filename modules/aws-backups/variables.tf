# Which part of the setup this account runs (apply the module once per account).
variable "create_management_resources" {
  description = "Org management account: org backup settings, delegated admin registration, org resource policy"
  type        = bool
  default     = false
}

variable "create_member_resources" {
  description = "Account backed up by the org policy: source vault (+ KMS key) and the IAM role the policy uses"
  type        = bool
  default     = false
}

variable "create_delegated_admin_resources" {
  description = "Central backup account: copy vault (+ KMS key, vault policy), org BACKUP_POLICY and attachments"
  type        = bool
  default     = false
}

variable "manage_organization" {
  description = "Manage aws_organizations_organization in this module (adds backup.amazonaws.com and BACKUP_POLICY to the existing values). Needs an import block in the root module. false = the organization is managed outside this module"
  type        = bool
  default     = false
}

# management
variable "delegated_admin_account_id" {
  description = "Account registered as AWS Backup delegated administrator"
  type        = string
  default     = ""
}

variable "global_settings" {
  description = "AWS Backup global settings, applied in the primary and copy region"
  type        = map(string)
  default = {
    isCrossAccountBackupEnabled     = "true"
    isMpaEnabled                    = "false"
    isDelegatedAdministratorEnabled = "true"
  }
}

# member
variable "source_vault_name" {
  description = "Vault the backup plan writes to in each member account"
  type        = string
  default     = ""
}

variable "backup_role_name" {
  description = "IAM role AWS Backup uses in each member account"
  type        = string
  default     = "aws-backup-org-role"
}

variable "backup_role_policy_arns" {
  description = "Managed policies attached to the backup role"
  type        = set(string)
  default = [
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup",
    "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores",
  ]
}

# delegated admin
variable "copy_vault_name" {
  description = "Destination vault (in the aws.copy region) for cross-account/cross-region copies"
  type        = string
  default     = ""
}

variable "source_account_ids" {
  description = "Accounts allowed to copy into the copy vault and use its KMS key"
  type        = list(string)
  default     = []
}

variable "create_rds_service_linked_role" {
  description = "Create AWSServiceRoleForRDS in the backup account (needed to receive RDS copies; AWS Backup can't create it)"
  type        = bool
  default     = true
}

variable "policy_name" {
  description = "Name of the org BACKUP_POLICY"
  type        = string
  default     = ""
}

variable "policy_target_ids" {
  description = "Account, OU or root IDs the backup policy is attached to"
  type        = set(string)
  default     = []
}

variable "plan_name" {
  description = "Backup plan (and tag selection) name created in member accounts"
  type        = string
  default     = ""
}

variable "plan_regions" {
  description = "Regions the backup plan is created in"
  type        = list(string)
  default     = []
}

variable "rule_name" {
  type    = string
  default = "daily"
}

variable "schedule_expression" {
  type    = string
  default = "cron(0 3 ? * * *)"
}

variable "start_backup_window_minutes" {
  type    = number
  default = 60
}

variable "complete_backup_window_minutes" {
  type    = number
  default = 720
}

variable "retention_days" {
  description = "Retention of recovery points in the source vault"
  type        = number
  default     = 7
}

variable "copy_retention_days" {
  description = "Retention of recovery points in the copy vault"
  type        = number
  default     = 7
}

variable "selection_tag_key" {
  type    = string
  default = "backup"
}

variable "selection_tag_value" {
  type    = string
  default = "true"
}
