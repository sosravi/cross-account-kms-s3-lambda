# cross_account_kms — Documentation

Documentation for the **cross_account_kms** Terraform project: a KMS key in the **shared services account** and an S3 bucket plus Lambda in the **application account**, with the Lambda using the cross-account key to encrypt data in S3.

## Contents

| Document | Description |
|----------|-------------|
| [Architecture](architecture.md) | Design overview, data flow, and component diagram |
| [Deployment](deployment.md) | Step-by-step deployment for shared services and application account |
| [Configuration](configuration.md) | Variables, Terraform outputs, and environment details |
| [Security](security.md) | IAM, KMS key policy, and security best practices |
| [Troubleshooting](troubleshooting.md) | Common issues and how to resolve them |

## Quick links

- **Project root:** [../README.md](../README.md)
- **Shared services (KMS):** `../sharedservices/`
- **Application account (S3 + Lambda):** `../application/`
