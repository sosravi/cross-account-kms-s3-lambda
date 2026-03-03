# cross_account_kms

Cross-account KMS + S3 + Lambda (Terraform).

**Shared services account:** KMS key (Terraform in `sharedservices/`)  
**Application account:** S3 bucket and Lambda (Terraform in `application/`).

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

- **Shared services account** (`sharedservices/`)  
  - Customer-managed KMS key with a key policy that allows the application account’s principals (e.g. Lambda role) to use it for encryption/decryption and data key generation.

- **Application account** (`application/`)  
  - S3 bucket with default **SSE-KMS** using the KMS key ARN from the shared services account.  
  - Lambda with an IAM role that has:
    - S3 PutObject/GetObject on the bucket  
    - KMS `GenerateDataKey`, `Decrypt`, `DescribeKey` on the cross-account key  
  - Lambda puts objects to S3; S3 uses the bucket’s default KMS key (shared services) for server-side encryption.

## Prerequisites

- Terraform >= 1.x  
- AWS CLI configured with two profiles (or env vars) for shared services and application account  
- **Application account’s AWS Account ID** (for the KMS key policy in shared services)  
- A globally unique S3 bucket name for the application account  

## Deploy

### 1. Deploy shared services account (KMS key)

```bash
cd sharedservices
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars: set application_account_id = "<APPLICATION_ACCOUNT_AWS_ID>"

# Use profile or env for shared services account
export AWS_PROFILE=shared-services
terraform init
terraform plan
terraform apply
```

Note the output **`kms_key_arn`** (and optionally `kms_key_id`).

### 2. Deploy application account (S3 + Lambda)

```bash
cd application
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars:
#   kms_key_arn = "<paste kms_key_arn from sharedservices output>"
#   bucket_name = "your-globally-unique-bucket-name"

export AWS_PROFILE=application
terraform init
terraform plan
terraform apply
```

### 3. Test the Lambda

Invoke the Lambda in the application account (it will put an object into the S3 bucket using the shared services KMS key):

```bash
aws lambda invoke --function-name cross_account_kms-put-encrypted \
  --payload '{}' \
  --cli-binary-format raw-in-base64-out \
  response.json --profile application
cat response.json
```

Check the bucket in the application account; the new object should be present and encrypted with the KMS key from the shared services account (object metadata will show SSE-KMS and the key ID).

## Project layout

```
sharedservices/     # Shared services account – KMS key
  main.tf
  variables.tf
  outputs.tf
  terraform.tfvars.example

application/        # Application account – S3 + Lambda
  main.tf
  variables.tf
  outputs.tf
  terraform.tfvars.example
  lambda/
    main.py

docs/               # Documentation
```

## Cleanup

```bash
# Application account first (references KMS key)
cd application && terraform destroy

# Then shared services account
cd sharedservices && terraform destroy
```

## Notes

- The KMS key policy in the shared services account allows the **application account root** to use the key; IAM in the application account restricts which role (the Lambda role) can actually call KMS via the IAM policy that references the key ARN.  
- For production, consider separate Terraform state backends per account (e.g. S3 + DynamoDB) and, if needed, pass the key ARN via remote state or a pipeline instead of manual copy.
