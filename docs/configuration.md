# Configuration Reference

## Account 1 (Central) — Variables

Defined in `account1/variables.tf`.

| Variable | Type | Required | Description |
|----------|------|----------|-------------|
| `account2_id` | `string` | Yes | AWS Account ID of the account that will use the KMS key (the account where S3 and Lambda run). |

### Example: `account1/terraform.tfvars`

```hcl
account2_id = "111122223333"
```

### Account 1 outputs

After `terraform apply` in `account1/`, use these outputs when configuring Account 2 or for reference:

| Output | Description |
|--------|-------------|
| `kms_key_id` | KMS key ID (e.g. `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`). |
| `kms_key_arn` | Full ARN of the key. **Use this in Account 2** for `kms_key_arn` and IAM. |
| `kms_key_alias` | Alias name, e.g. `alias/cross-account-s3-encryption`. |

---

## Account 2 — Variables

Defined in `account2/variables.tf`.

| Variable | Type | Required | Default | Description |
|----------|------|----------|---------|-------------|
| `kms_key_arn` | `string` | Yes | — | ARN of the KMS key in Account 1 (from Account 1’s `kms_key_arn` output). |
| `bucket_name` | `string` | Yes | — | Name of the S3 bucket. Must be globally unique. |
| `project_name` | `string` | No | `"cross-account-kms-test"` | Prefix used for Lambda function name and IAM role name. |

### Example: `account2/terraform.tfvars`

```hcl
kms_key_arn  = "arn:aws:kms:us-east-1:000000000000:key/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
bucket_name  = "my-org-encrypted-data-123456789012"
project_name = "cross-account-kms-test"
```

### Account 2 outputs

After `terraform apply` in `account2/`:

| Output | Description |
|--------|-------------|
| `bucket_name` | S3 bucket name. |
| `bucket_arn` | S3 bucket ARN. |
| `lambda_function_name` | Lambda function name (for `aws lambda invoke`). |
| `lambda_function_arn` | Lambda function ARN. |
| `lambda_role_arn` | IAM role ARN used by the Lambda (for auditing or key policy refinements). |

---

## Lambda environment variables

The Terraform in Account 2 sets these environment variables on the Lambda function:

| Variable | Source | Purpose |
|----------|--------|---------|
| `BUCKET_NAME` | `aws_s3_bucket.encrypted.id` | Bucket to write to. |
| `KMS_KEY_ARN` | `var.kms_key_arn` | KMS key ARN; Lambda can pass it as `SSEKMSKeyId` on `PutObject` for explicit SSE-KMS. |

---

## Terraform and provider versions

- **account1/versions.tf:** Terraform >= 1.0, AWS provider >= 5.0.
- **account2/versions.tf:** Terraform >= 1.0, AWS provider >= 5.0, `hashicorp/archive` >= 2.0 (for the Lambda zip).

---

## Using a different AWS region

By default, Terraform uses the region from your environment (e.g. `AWS_DEFAULT_REGION`) or profile. To pin a region, add a provider block.

**Account 1** — create or edit `account1/main.tf` and set the provider:

```hcl
provider "aws" {
  region = "us-east-1"   # or your chosen region
}
```

**Account 2** — same idea in `account2/main.tf`:

```hcl
provider "aws" {
  region = "us-east-1"
}
```

Ensure the KMS key in Account 1 is in the same region you use for S3 and Lambda in Account 2 (or follow AWS cross-region KMS usage if you intentionally use different regions).
