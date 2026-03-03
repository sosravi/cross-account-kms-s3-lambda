# Cross-Account KMS + S3 + Lambda (Terraform)

**Account 1 (central):** KMS key  
**Account 2:** S3 bucket and Lambda that encrypt data with Account 1’s KMS key and store it in the bucket.

## Documentation

Full documentation is in the **[docs/](docs/)** folder:

| Document | Description |
|----------|-------------|
| [docs/README.md](docs/README.md) | Documentation index |
| [Architecture](docs/architecture.md) | Design, diagram, and data flow |
| [Deployment](docs/deployment.md) | Step-by-step deployment guide |
| [Configuration](docs/configuration.md) | Variables, outputs, and options |
| [Security](docs/security.md) | KMS key policy, IAM, and best practices |
| [Troubleshooting](docs/troubleshooting.md) | Common issues and fixes |

---

## Architecture

- **Account 1**  
  - Customer-managed KMS key with a key policy that allows Account 2’s principals (e.g. Lambda role) to use it for encryption/decryption and data key generation.

- **Account 2**  
  - S3 bucket with default **SSE-KMS** using the KMS key ARN from Account 1.  
  - Lambda with an IAM role that has:
    - S3 PutObject/GetObject on the bucket  
    - KMS `GenerateDataKey`, `Decrypt`, `DescribeKey` on the cross-account key  
  - Lambda puts objects to S3; S3 uses the bucket’s default KMS key (Account 1) for server-side encryption.

## Prerequisites

- Terraform >= 1.x  
- AWS CLI configured with two profiles (or env vars) for Account 1 and Account 2  
- Account 2’s **Account ID** (for the KMS key policy in Account 1)  
- A globally unique S3 bucket name for Account 2  

## Deploy

### 1. Deploy Account 1 (KMS key)

```bash
cd account1
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars: set account2_id = "<ACCOUNT_2_AWS_ACCOUNT_ID>"

# Use profile or env for Account 1
export AWS_PROFILE=account1   # or AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY for account 1
terraform init
terraform plan
terraform apply
```

Note the output **`kms_key_arn`** (and optionally `kms_key_id`).

### 2. Deploy Account 2 (S3 + Lambda)

```bash
cd account2
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars:
#   kms_key_arn = "<paste kms_key_arn from account1 output>"
#   bucket_name = "your-globally-unique-bucket-name"

export AWS_PROFILE=account2   # or credentials for Account 2
terraform init
terraform plan
terraform apply
```

### 3. Test the Lambda

Invoke the Lambda in Account 2 (it will put an object into the S3 bucket using the cross-account KMS key):

```bash
aws lambda invoke --function-name cross-account-kms-test-put-encrypted \
  --payload '{}' \
  --cli-binary-format raw-in-base64-out \
  response.json --profile account2
cat response.json
```

Check the bucket in Account 2; the new object should be present and encrypted with the KMS key from Account 1 (object metadata will show SSE-KMS and the key ID).

## Project layout

```
account1/           # Account 1 – KMS key
  main.tf
  variables.tf
  outputs.tf
  terraform.tfvars.example

account2/            # Account 2 – S3 + Lambda
  main.tf
  variables.tf
  outputs.tf
  terraform.tfvars.example
  lambda/
    main.py
```

## Cleanup

```bash
# Account 2 first (references KMS key)
cd account2 && terraform destroy

# Then Account 1
cd account1 && terraform destroy
```

## Notes

- The KMS key policy in Account 1 allows **Account 2 root** to use the key; IAM in Account 2 restricts which role (the Lambda role) can actually call KMS via the IAM policy that references the key ARN.  
- For production, consider separate Terraform state backends per account (e.g. S3 + DynamoDB) and, if needed, pass the key ARN via remote state or a pipeline instead of manual copy.
