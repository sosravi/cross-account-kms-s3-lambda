# Security

This document describes the security model of the cross-account KMS + S3 + Lambda setup and recommended practices.

## Trust model

- **Shared services account** owns the KMS key and decides which other accounts (and, indirectly, which principals) may use it via the **key policy**.
- **Application account** decides which principals (e.g. the Lambda role) can call KMS and S3 via **IAM policies** in the application account.

Access is granted only if both the key policy (shared services) and the IAM policy (application account) allow the action.

---

## KMS key policy (shared services)

The key policy in the shared services account has two main statements:

1. **Shared services root**  
   - Principal: `arn:aws:iam::<SHARED_SERVICES_ACCOUNT_ID>:root`  
   - Actions: `kms:*`  
   - Ensures account admins can manage the key (rotate, delete, change policy, etc.).

2. **Application account**  
   - Principal: `arn:aws:iam::<APPLICATION_ACCOUNT_ID>:root`  
   - Actions: `kms:Decrypt`, `kms:GenerateDataKey`, `kms:GenerateDataKeyWithoutPlaintext`, `kms:DescribeKey`  
   - Allows any principal in the application account to use the key **only if** that principal also has an IAM policy in the application account that allows the same actions on this key.  
   - No `kms:*` or key management actions; the application account cannot alter the key or its policy.

Using the application account’s **root** in the key policy is standard: it delegates “who in the application account can use this key” to IAM there. You can later restrict the key policy to a specific role ARN (e.g. the Lambda role) if you want key usage limited to that role only.

---

## IAM in the application account

### Lambda execution role

The Lambda runs with a single IAM role that has:

1. **Basic Lambda execution**  
   - Managed policy `AWSLambdaBasicExecutionRole` for CloudWatch Logs.

2. **S3**  
   - `s3:PutObject`, `s3:GetObject`, `s3:ListBucket` on the encrypted bucket and its objects only.

3. **KMS**  
   - `kms:Decrypt`, `kms:GenerateDataKey`, `kms:GenerateDataKeyWithoutPlaintext`, `kms:DescribeKey` on the **specific** key ARN (shared services key).  
   - No other keys and no key management actions.

Principle of least privilege: the role can only use that one key and that one bucket.

---

## S3 encryption

- The bucket has a **default server-side encryption** configuration (SSE-KMS) with the shared services key.
- All new objects use that key unless overridden per request. Object metadata will show `ServerSideEncryption: aws:kms` and the key ID.
- Bucket key (S3 Bucket Keys) is enabled to reduce KMS request volume and cost.

---

## Best practices

1. **Separate Terraform state per account**  
   Use a remote backend (e.g. S3 + DynamoDB) per account so state is isolated and optionally locked.

2. **Limit key policy to specific roles (optional)**  
   Instead of `arn:aws:iam::<APPLICATION_ACCOUNT_ID>:root`, you can set `Principal` to the Lambda role ARN. Then only that role can use the key, even if other IAM policies in the application account reference the key. Requires knowing the role ARN (e.g. from the application stack’s Terraform output) and may require a two-pass or data-source setup.

3. **Use least privilege in the application account**  
   Keep the Lambda role’s S3 and KMS permissions scoped to the single bucket and single key.

4. **Enable and protect CloudTrail**  
   In both accounts, use CloudTrail to log API calls (including KMS and S3). In the shared services account, KMS and CloudTrail help you audit who used the key and when.

5. **Key rotation**  
   The Terraform config enables automatic annual key rotation for the customer-managed key. Keep it enabled unless you have a specific reason to disable it.

6. **Avoid committing secrets**  
   Do not commit `terraform.tfvars` if it ever contains secrets. Use `terraform.tfvars.example` (without real IDs) and keep real values in a secure store or CI/CD variables.

7. **Destroy order**  
   Always run `terraform destroy` in the application account before shared services so no resources reference the key when it is scheduled for deletion.

---

## Summary

| Layer | What it controls |
|-------|-------------------|
| **KMS key policy (shared services)** | Which accounts (and optionally which roles) can use the key for crypto operations. |
| **IAM in the application account** | Which principals (e.g. Lambda role) can call KMS and S3. |
| **S3 bucket config** | Which KMS key is used as the default for new objects. |

Together, this gives centralized key ownership in the shared services account and limited, auditable use from the application account.
