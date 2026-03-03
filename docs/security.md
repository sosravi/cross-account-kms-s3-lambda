# Security

This document describes the security model of the cross-account KMS + S3 + Lambda setup and recommended practices.

## Trust model

- **Account 1** owns the KMS key and decides which other accounts (and, indirectly, which principals) may use it via the **key policy**.
- **Account 2** decides which principals (e.g. the Lambda role) can call KMS and S3 via **IAM policies** in Account 2.

Access is granted only if both the key policy (Account 1) and the IAM policy (Account 2) allow the action.

---

## KMS key policy (Account 1)

The key policy in Account 1 has two main statements:

1. **Account 1 root**  
   - Principal: `arn:aws:iam::<ACCOUNT_1_ID>:root`  
   - Actions: `kms:*`  
   - Ensures account admins can manage the key (rotate, delete, change policy, etc.).

2. **Account 2 (consumer account)**  
   - Principal: `arn:aws:iam::<ACCOUNT_2_ID>:root`  
   - Actions: `kms:Decrypt`, `kms:GenerateDataKey`, `kms:GenerateDataKeyWithoutPlaintext`, `kms:DescribeKey`  
   - Allows any principal in Account 2 to use the key **only if** that principal also has an IAM policy in Account 2 that allows the same actions on this key.  
   - No `kms:*` or key management actions; Account 2 cannot alter the key or its policy.

Using Account 2’s **root** in the key policy is standard: it delegates “who in Account 2 can use this key” to IAM in Account 2. You can later restrict the key policy to a specific role ARN (e.g. the Lambda role) if you want key usage limited to that role only.

---

## IAM in Account 2

### Lambda execution role

The Lambda runs with a single IAM role that has:

1. **Basic Lambda execution**  
   - Managed policy `AWSLambdaBasicExecutionRole` for CloudWatch Logs.

2. **S3**  
   - `s3:PutObject`, `s3:GetObject`, `s3:ListBucket` on the encrypted bucket and its objects only.

3. **KMS**  
   - `kms:Decrypt`, `kms:GenerateDataKey`, `kms:GenerateDataKeyWithoutPlaintext`, `kms:DescribeKey` on the **specific** key ARN (Account 1’s key).  
   - No other keys and no key management actions.

Principle of least privilege: the role can only use that one key and that one bucket.

---

## S3 encryption

- The bucket has a **default server-side encryption** configuration (SSE-KMS) with Account 1’s key.
- All new objects use that key unless overridden per request. Object metadata will show `ServerSideEncryption: aws:kms` and the key ID.
- Bucket key (S3 Bucket Keys) is enabled to reduce KMS request volume and cost.

---

## Best practices

1. **Separate Terraform state per account**  
   Use a remote backend (e.g. S3 + DynamoDB) per account so state is isolated and optionally locked.

2. **Limit key policy to specific roles (optional)**  
   Instead of `arn:aws:iam::<ACCOUNT_2_ID>:root`, you can set `Principal` to the Lambda role ARN. Then only that role can use the key, even if other IAM policies in Account 2 reference the key. Requires knowing the role ARN (e.g. from Account 2’s Terraform output) and may require a two-pass or data-source setup.

3. **Use least privilege in Account 2**  
   Keep the Lambda role’s S3 and KMS permissions scoped to the single bucket and single key.

4. **Enable and protect CloudTrail**  
   In both accounts, use CloudTrail to log API calls (including KMS and S3). In Account 1, KMS and CloudTrail help you audit who used the key and when.

5. **Key rotation**  
   The Terraform config enables automatic annual key rotation for the customer-managed key. Keep it enabled unless you have a specific reason to disable it.

6. **Avoid committing secrets**  
   Do not commit `terraform.tfvars` if it ever contains secrets. Use `terraform.tfvars.example` (without real IDs) and keep real values in a secure store or CI/CD variables.

7. **Destroy order**  
   Always run `terraform destroy` in Account 2 before Account 1 so no resources reference the key when it is scheduled for deletion.

---

## Summary

| Layer | What it controls |
|-------|-------------------|
| **KMS key policy (Account 1)** | Which accounts (and optionally which roles) can use the key for crypto operations. |
| **IAM in Account 2** | Which principals (e.g. Lambda role) can call KMS and S3. |
| **S3 bucket config** | Which KMS key is used as the default for new objects. |

Together, this gives centralized key ownership in Account 1 and limited, auditable use from Account 2.
