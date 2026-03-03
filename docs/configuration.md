# Configuration Reference

## Shared services — Variables

Defined in `sharedservices/variables.tf`.

| Variable | Type | Required | Description |
|----------|------|----------|-------------|
| `application_account_id` | `string` | Yes | AWS Account ID of the application account (where S3 and Lambda run). |

### Example: `sharedservices/terraform.tfvars`

```hcl
application_account_id = "111122223333"
```

### Shared services outputs

After `terraform apply` in `sharedservices/`, use these outputs when configuring the application stack or for reference:

| Output | Description |
|--------|-------------|
| `kms_key_id` | KMS key ID (e.g. `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`). |
| `kms_key_arn` | Full ARN of the key. **Use this in Account 2** for `kms_key_arn` and IAM. |
| `kms_key_alias` | Alias name, e.g. `alias/cross-account-s3-encryption`. |

---

## Application account — Variables

Defined in `application/variables.tf`.

| Variable | Type | Required | Default | Description |
|----------|------|----------|---------|-------------|
| `kms_key_arn` | `string` | Yes | — | ARN of the KMS key in the shared services account (from shared services’ `kms_key_arn` output). |
| `bucket_name` | `string` | Yes | — | Name of the S3 bucket. Must be globally unique. |
| `project_name` | `string` | No | `"cross_account_kms"` | Prefix used for Lambda function name and IAM role name. |

### Example: `application/terraform.tfvars`

```hcl
kms_key_arn  = "arn:aws:kms:us-east-1:000000000000:key/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
bucket_name  = "my-org-encrypted-data-123456789012"
project_name = "cross_account_kms"
```

### Application account outputs

After `terraform apply` in `application/`:

| Output | Description |
|--------|-------------|
| `bucket_name` | S3 bucket name. |
| `bucket_arn` | S3 bucket ARN. |
| `lambda_function_name` | Lambda function name (for `aws lambda invoke`). |
| `lambda_function_arn` | Lambda function ARN. |
| `lambda_role_arn` | IAM role ARN used by the Lambda (for auditing or key policy refinements). |

---

## Lambda environment variables

The Terraform in the application stack sets these environment variables on the Lambda function:

| Variable | Source | Purpose |
|----------|--------|---------|
| `BUCKET_NAME` | `aws_s3_bucket.encrypted.id` | Bucket to write to. |
| `KMS_KEY_ARN` | `var.kms_key_arn` | KMS key ARN; Lambda can pass it as `SSEKMSKeyId` on `PutObject` for explicit SSE-KMS. |

---

## Terraform and provider versions

- **sharedservices/versions.tf:** Terraform >= 1.0, AWS provider >= 5.0.
- **application/versions.tf:** Terraform >= 1.0, AWS provider >= 5.0, `hashicorp/archive` >= 2.0 (for the Lambda zip).

---

## Using a different AWS region

By default, Terraform uses the region from your environment (e.g. `AWS_DEFAULT_REGION`) or profile. To pin a region, add a provider block.

**Shared services** — create or edit `sharedservices/main.tf` and set the provider:

```hcl
provider "aws" {
  region = "us-east-1"   # or your chosen region
}
```

**Application** — same idea in `application/main.tf`:

```hcl
provider "aws" {
  region = "us-east-1"
}
```

Ensure the KMS key in shared services is in the same region you use for S3 and Lambda in the application account (or follow AWS cross-region KMS usage if you intentionally use different regions).
