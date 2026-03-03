# Troubleshooting

Common issues and how to resolve them when using the cross-account KMS + S3 + Lambda setup.

---

## Lambda: "Access Denied" or KMS errors when putting to S3

**Symptoms:** Lambda invocation fails with `AccessDeniedException` or similar when writing to S3, or error mentions KMS.

**Checks:**

1. **Key policy (Account 1)**  
   Ensure the KMS key policy allows Account 2. The principal should be `arn:aws:iam::<ACCOUNT_2_ID>:root` and the statement must include at least:
   - `kms:GenerateDataKey`
   - `kms:DescribeKey`  
   Verify `account2_id` in Account 1’s `terraform.tfvars` is the correct 12-digit Account 2 ID.

2. **IAM role in Account 2**  
   The Lambda role must have:
   - S3: `s3:PutObject` (and optionally `s3:GetObject`, `s3:ListBucket`) on the bucket.
   - KMS: `kms:GenerateDataKey`, `kms:DescribeKey` (and typically `kms:Decrypt`) on the **exact** KMS key ARN used by the bucket.  
   Confirm `kms_key_arn` in Account 2’s Terraform matches the key ARN from Account 1’s output.

3. **Key and bucket in same region**  
   For default bucket encryption, the KMS key and the S3 bucket should be in the same region. If they are in different regions, use a key in the bucket’s region or adapt for cross-region KMS if your use case requires it.

---

## "ResourceNotFoundException" or "Invalid key ID" for KMS

**Symptoms:** S3 or Lambda reports that the KMS key was not found or is invalid.

**Checks:**

1. **Correct key ARN in Account 2**  
   Use the full key ARN from Account 1:  
   `arn:aws:kms:<region>:<account1-id>:key/<key-id>`  
   Not the alias ARN (e.g. `alias/cross-account-s3-encryption`) unless you have explicitly configured the bucket/ Lambda to use the alias.

2. **Region**  
   Key and bucket (and Lambda) should be in the same region unless you have a cross-region setup.

3. **Key state**  
   In Account 1, confirm the key is not disabled or pending deletion (KMS console or CLI).

---

## S3 bucket "Access Denied" on PutObject

**Symptoms:** Lambda has KMS permissions but still cannot put objects into the bucket.

**Checks:**

1. **Lambda role S3 policy**  
   The role must have `s3:PutObject` on the bucket. Resource should be:
   - `arn:aws:s3:::BUCKET_NAME`
   - `arn:aws:s3:::BUCKET_NAME/*`

2. **Bucket policy**  
   This Terraform does not add a bucket policy that denies access. If you added one, ensure it does not deny the Lambda role’s `s3:PutObject`.

3. **Block public access**  
   Default block-public-access settings do not block the Lambda (same account). If you changed them, ensure they do not block the role’s access.

---

## Wrong account or profile when running Terraform

**Symptoms:** Resources created in the wrong account, or "key not found" because you applied Account 2 with Account 1 credentials (or vice versa).

**Fix:**

- Use a distinct AWS profile per account and set it before each `terraform` run:
  - Account 1: `export AWS_PROFILE=account1`
  - Account 2: `export AWS_PROFILE=account2`
- Or use `AWS_PROFILE=account1 terraform apply` (and similarly for Account 2).
- Confirm with:
  ```bash
  aws sts get-caller-identity --profile account1
  aws sts get-caller-identity --profile account2
  ```

---

## Terraform state or "key ARN not set" in Account 2

**Symptoms:** Account 2 plan/apply fails because `kms_key_arn` is empty or wrong.

**Fix:**

1. Deploy Account 1 first and run `terraform output kms_key_arn`.
2. Put that value in `account2/terraform.tfvars` as `kms_key_arn`.
3. Re-run `terraform plan` and `terraform apply` in Account 2.

---

## Lambda not found when invoking

**Symptoms:** `ResourceNotFoundException` when calling `aws lambda invoke` with a function name.

**Checks:**

1. **Function name**  
   Use the exact name from Account 2’s Terraform output:
   ```bash
   cd account2 && terraform output lambda_function_name
   ```
   Default is `cross-account-kms-test-put-encrypted` if `project_name` is unchanged.

2. **Profile and region**  
   Invoke with the same profile and region as the Lambda:
   ```bash
   aws lambda invoke --function-name $(cd account2 && terraform output -raw lambda_function_name) \
     --payload '{}' --cli-binary-format raw-in-base64-out \
     response.json --profile account2 --region us-east-1
   ```

---

## KMS key stuck in "Pending deletion"

Customer-managed keys have a minimum deletion window (e.g. 30 days). You cannot use a key that is pending deletion.

**To cancel deletion (Account 1):**

```bash
aws kms cancel-key-deletion --key-id <key-id> --profile account1
```

**To delete again later:** Run `terraform destroy` in Account 1 again (or schedule deletion via CLI/console) after Account 2 no longer references the key.

---

## Getting more detail

- **Lambda logs:** In Account 2, check CloudWatch Logs for the Lambda’s log group (e.g. `/aws/lambda/cross-account-kms-test-put-encrypted`).
- **KMS usage:** In Account 1, use CloudTrail to see `GenerateDataKey`, `Decrypt`, etc., and the principal (Account 2 role) making the requests.
- **S3:** Use S3 server access logging or CloudTrail data events if you need to audit object-level access.
