# Vault encryption key is immutable once the vault exists: CMK from day one.
resource "aws_kms_key" "source" {
  count               = var.create_member_resources ? 1 : 0
  description         = "AWS Backup vault ${var.source_vault_name}"
  enable_key_rotation = true
}

resource "aws_kms_alias" "source" {
  count         = var.create_member_resources ? 1 : 0
  name          = "alias/backup-${var.source_vault_name}"
  target_key_id = aws_kms_key.source[0].key_id
}

resource "aws_backup_vault" "source" {
  count       = var.create_member_resources ? 1 : 0
  name        = var.source_vault_name
  kms_key_arn = aws_kms_key.source[0].arn
}

resource "aws_iam_role" "backup" {
  count = var.create_member_resources ? 1 : 0
  name  = var.backup_role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "backup.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "backup" {
  for_each   = var.create_member_resources ? var.backup_role_policy_arns : toset([])
  role       = aws_iam_role.backup[0].name
  policy_arn = each.value
}
