# Troubleshooting

Common issues and how to resolve them when using the cross-account KMS + S3 + Lambda setup.

---

## Lambda: "Access Denied" or KMS errors when putting to S3

**Symptoms:** Lambda invocation fails with `AccessDeniedException` or similar when writing to S3, or error mentions KMS.

**Checks:**

1. **Key policy (shared services)**  
   Ensure the KMS key policy allows the application account. The principal should be `arn:aws:iam::<ACCOUNT_2_ID>:root` and the statement must include at least:
   - `kms:GenerateDataKey`
   - `kms:DescribeKey`  
   Verify `application_account_id` in shared services’ `terraform.tfvars` is the correct 12-digit application account ID.

2. **IAM role in the application account**  
   The Lambda role must have:
   - S3: `s3:PutObject` (and optionally `s3:GetObject`, `s3:ListBucket`) on the bucket.
   - KMS: `kms:GenerateDataKey`, `kms:DescribeKey` (and typically `kms:Decrypt`) on the **exact** KMS key ARN used by the bucket.  
   Confirm `kms_key_arn` in the application Terraform matches the key ARN from shared services’ output.

3. **Key and bucket in same region**  
   For default bucket encryption, the KMS key and the S3 bucket should be in the same region. If they are in different regions, use a key in the bucket’s region or adapt for cross-region KMS if your use case requires it.

---

## "ResourceNotFoundException" or "Invalid key ID" for KMS

**Symptoms:** S3 or Lambda reports that the KMS key was not found or is invalid.

**Checks:**

1. **Correct key ARN in the application account**  
   Use the full key ARN from the shared services account:  
   `arn:aws:kms:<region>:<shared-services-account-id>:key/<key-id>`  
   Not the alias ARN (e.g. `alias/cross-account-s3-encryption`) unless you have explicitly configured the bucket/ Lambda to use the alias.

2. **Region**  
   Key and bucket (and Lambda) should be in the same region unless you have a cross-region setup.

3. **Key state**  
   In the shared services account, confirm the key is not disabled or pending deletion (KMS console or CLI).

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
  - Shared services: `export AWS_PROFILE=shared-services`
  - Application: `export AWS_PROFILE=application`
- Or use `AWS_PROFILE=shared-services terraform apply` (and similarly for the application account).
- Confirm with:
  ```bash
  aws sts get-caller-identity --profile shared-services
  aws sts get-caller-identity --profile application
  ```

---

## Terraform state or "key ARN not set" in Account 2

**Symptoms:** Application plan/apply fails because `kms_key_arn` is empty or wrong.

**Fix:**

1. Deploy shared services first and run `terraform output kms_key_arn`.
2. Put that value in `application/terraform.tfvars` as `kms_key_arn`.
3. Re-run `terraform plan` and `terraform apply` in the application directory.

---

## Lambda not found when invoking

**Symptoms:** `ResourceNotFoundException` when calling `aws lambda invoke` with a function name.

**Checks:**

1. **Function name**  
   Use the exact name from the application Terraform output:
   ```bash
   cd application && terraform output lambda_function_name
   ```
   Default is `cross_account_kms-put-encrypted` if `project_name` is unchanged.

2. **Profile and region**  
   Invoke with the same profile and region as the Lambda:
   ```bash
   aws lambda invoke --function-name $(cd application && terraform output -raw lambda_function_name) \
     --payload '{}' --cli-binary-format raw-in-base64-out \
     response.json --profile application --region us-east-1
   ```

---

## KMS key stuck in "Pending deletion"

Customer-managed keys have a minimum deletion window (e.g. 30 days). You cannot use a key that is pending deletion.

**To cancel deletion (shared services account):**

```bash
aws kms cancel-key-deletion --key-id <key-id> --profile shared-services
```

**To delete again later:** Run `terraform destroy` in shared services again (or schedule deletion via CLI/console) after the application account no longer references the key.

---

## Getting more detail

- **Lambda logs:** In the application account, check CloudWatch Logs for the Lambda’s log group (e.g. `/aws/lambda/cross_account_kms-put-encrypted`).
- **KMS usage:** In the shared services account, use CloudTrail to see `GenerateDataKey`, `Decrypt`, etc., and the principal (application account role) making the requests.
- **S3:** Use S3 server access logging or CloudTrail data events if you need to audit object-level access.
