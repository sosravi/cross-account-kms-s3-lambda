# Deployment Guide

This guide walks through deploying the cross-account KMS + S3 + Lambda solution in the correct order.

## Prerequisites

Before you begin, ensure you have:

- **Terraform** >= 1.0 installed.
- **AWS CLI** installed and configured.
- **Two AWS accounts** (Account 1 and Account 2).
- **Credentials** for each account (e.g. IAM user or role). Recommended: use [named profiles](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-profiles.html) (e.g. `account1`, `account2`).
- **Account 2’s AWS Account ID** (12-digit number). You need this for the KMS key policy in Account 1.
- A **globally unique S3 bucket name** for the bucket in Account 2.

### Get Account 2’s ID

Using the profile (or credentials) for Account 2:

```bash
aws sts get-caller-identity --profile account2 --query Account --output text
```

Save this value; you will use it as `account2_id` in Account 1.

---

## Step 1: Deploy Account 1 (KMS key)

Account 1 creates the KMS key and a key policy that allows Account 2 to use it.

1. **Go to the Account 1 Terraform directory:**

   ```bash
   cd account1
   ```

2. **Create your tfvars file:**

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

3. **Edit `terraform.tfvars`** and set Account 2’s ID:

   ```hcl
   account2_id = "111122223333"   # Replace with your Account 2 ID
   ```

4. **Use Account 1 credentials.** For example:

   ```bash
   export AWS_PROFILE=account1
   ```

5. **Initialize and apply:**

   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

6. **Capture the KMS key ARN** from the output:

   ```bash
   terraform output kms_key_arn
   ```

   Copy this value; you will use it in Account 2 as `kms_key_arn`.

---

## Step 2: Deploy Account 2 (S3 + Lambda)

Account 2 creates the S3 bucket (with default SSE-KMS using the key from Account 1), the Lambda function, and the IAM role.

1. **Go to the Account 2 Terraform directory:**

   ```bash
   cd account2
   ```

2. **Create your tfvars file:**

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

3. **Edit `terraform.tfvars`** and set:

   - `kms_key_arn` — paste the value from Account 1’s `terraform output kms_key_arn`.
   - `bucket_name` — a globally unique bucket name (e.g. `my-org-encrypted-data-123456789012`).
   - Optionally `project_name` (default is `cross-account-kms-test`).

   Example:

   ```hcl
   kms_key_arn  = "arn:aws:kms:us-east-1:000000000000:key/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
   bucket_name  = "my-org-encrypted-data-123456789012"
   project_name = "cross-account-kms-test"
   ```

4. **Use Account 2 credentials.** For example:

   ```bash
   export AWS_PROFILE=account2
   ```

5. **Initialize and apply:**

   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

---

## Step 3: Verify the deployment

### Invoke the Lambda (Account 2)

Using Account 2’s profile:

```bash
aws lambda invoke \
  --function-name cross-account-kms-test-put-encrypted \
  --payload '{}' \
  --cli-binary-format raw-in-base64-out \
  response.json \
  --profile account2

cat response.json
```

You should see a JSON response with `bucket`, `key`, and `kms_key_arn`.

### Check S3 (Account 2)

List objects in the bucket (replace with your bucket name):

```bash
aws s3 ls s3://YOUR_BUCKET_NAME/test/ --profile account2
```

Inspect object metadata to confirm SSE-KMS and the key ID (Account 1’s key):

```bash
aws s3api head-object --bucket YOUR_BUCKET_NAME --key "test/encrypted-<request-id>.json" --profile account2
```

Look for `ServerSideEncryption: aws:kms` and `SSEKMSKeyId` matching the key in Account 1.

---

## Deployment order summary

| Order | Account | Action |
|-------|---------|--------|
| 1 | Account 1 | Deploy KMS key and key policy (`account1/`). |
| 2 | Account 2 | Deploy S3 bucket, Lambda, and IAM (`account2/`) using the key ARN from step 1. |
| 3 | Account 2 | Invoke Lambda and verify object in S3. |

---

## Cleanup (destroy)

Destroy in reverse order so that nothing in Account 2 still references the key when you remove it in Account 1.

1. **Destroy Account 2:**

   ```bash
   cd account2
   export AWS_PROFILE=account2
   terraform destroy
   ```

2. **Destroy Account 1:**

   ```bash
   cd account1
   export AWS_PROFILE=account1
   terraform destroy
   ```

KMS keys have a deletion window (e.g. 30 days). The key is scheduled for deletion; it can be cancelled during that period if needed.
