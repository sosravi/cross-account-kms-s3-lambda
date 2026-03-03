variable "kms_key_arn" {
  description = "ARN of the KMS key in the shared services account (from sharedservices Terraform output)"
  type        = string
}

variable "bucket_name" {
  description = "Name of the S3 bucket for encrypted objects"
  type        = string
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "cross_account_kms"
}
