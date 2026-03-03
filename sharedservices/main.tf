# =============================================================================
# Shared services account - KMS key for cross-account encryption
# =============================================================================

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_kms_key" "cross_account" {
  description             = "KMS key for cross-account S3 encryption (application account Lambda)"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow application account Lambda to use key"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.application_account_id}:root"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:GenerateDataKeyWithoutPlaintext",
          "kms:DescribeKey"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_kms_alias" "cross_account" {
  name          = "alias/cross-account-s3-encryption"
  target_key_id = aws_kms_key.cross_account.key_id
}
