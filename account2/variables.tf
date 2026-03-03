variable "kms_key_arn" {
  description = "ARN of the KMS key in Account 1 (from account1 Terraform output)"
  type        = string
}

variable "bucket_name" {
  description = "Name of the S3 bucket for encrypted objects"
  type        = string
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "cross-account-kms-test"
}
