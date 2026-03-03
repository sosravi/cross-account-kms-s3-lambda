output "kms_key_id" {
  description = "KMS key ID (use this in application account for S3 encryption)"
  value       = aws_kms_key.cross_account.key_id
}

output "kms_key_arn" {
  description = "KMS key ARN (use this in application account IAM policy and S3 bucket config)"
  value       = aws_kms_key.cross_account.arn
}

output "kms_key_alias" {
  description = "KMS key alias"
  value       = aws_kms_alias.cross_account.name
}
