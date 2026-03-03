# Deployment Guide

This guide walks through deploying the cross-account KMS + S3 + Lambda solution in the correct order.

## Prerequisites

Before you begin, ensure you have:

- **Terraform** >= 1.0 installed.
- **AWS CLI** installed and configured.
- **Two AWS accounts** (Account 1 and Account 2).
- **Credentials** for each account (e.g. IAM user or role). Recommended: use [named profiles](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-profiles.html) (e.g. `shared-services`, `application`).
- **Application account’s AWS Account ID** (12-digit number). You need this for the KMS key policy in shared services.
- A **globally unique S3 bucket name** for the bucket in the application account.

### Get application account ID

Using the profile (or credentials) for the application account:

```bash
aws sts get-caller-identity --profile application --query Account --output text
```

Save this value; you will use it as `application_account_id` in shared services.

---

## Step 1: Deploy shared services account (KMS key)

The shared services account creates the KMS key and a key policy that allows the application account to use it.

1. **Go to the shared services Terraform directory:**

   ```bash
   cd sharedservices
   ```

2. **Create your tfvars file:**

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

3. **Edit `terraform.tfvars`** and set the application account ID:

   ```hcl
   application_account_id = "111122223333"   # Replace with your application account ID
   ```

4. **Use shared services credentials.** For example:

   ```bash
   export AWS_PROFILE=shared-services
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

   Copy this value; you will use it in the application stack as `kms_key_arn`.

---

## Step 2: Deploy application account (S3 + Lambda)

The application account creates the S3 bucket (with default SSE-KMS using the key from shared services), the Lambda function, and the IAM role.

1. **Go to the application Terraform directory:**

   ```bash
   cd application
   ```

2. **Create your tfvars file:**

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

3. **Edit `terraform.tfvars`** and set:

   - `kms_key_arn` — paste the value from shared services’ `terraform output kms_key_arn`.
   - `bucket_name` — a globally unique bucket name (e.g. `my-org-encrypted-data-123456789012`).
   - Optionally `project_name` (default is `cross_account_kms`).

   Example:

   ```hcl
   kms_key_arn  = "arn:aws:kms:us-east-1:000000000000:key/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
   bucket_name  = "my-org-encrypted-data-123456789012"
   project_name = "cross_account_kms"
   ```

4. **Use application account credentials.** For example:

   ```bash
   export AWS_PROFILE=application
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
  --function-name cross_account_kms-put-encrypted \
  --payload '{}' \
  --cli-binary-format raw-in-base64-out \
  response.json \
  --profile application

cat response.json
```

You should see a JSON response with `bucket`, `key`, and `kms_key_arn`.

### Check S3 (Account 2)

List objects in the bucket (replace with your bucket name):

```bash
aws s3 ls s3://YOUR_BUCKET_NAME/test/ --profile application
```

Inspect object metadata to confirm SSE-KMS and the key ID (Account 1’s key):

```bash
aws s3api head-object --bucket YOUR_BUCKET_NAME --key "test/encrypted-<request-id>.json" --profile application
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

Destroy in reverse order so that nothing in the application account still references the key when you remove it in shared services.

1. **Destroy application account:**

   ```bash
   cd application
   export AWS_PROFILE=application
   terraform destroy
   ```

2. **Destroy shared services account:**

   ```bash
   cd sharedservices
   export AWS_PROFILE=shared-services
   terraform destroy
   ```

KMS keys have a deletion window (e.g. 30 days). The key is scheduled for deletion; it can be cancelled during that period if needed.
