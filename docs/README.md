# Cross-Account KMS + S3 + Lambda — Documentation

Documentation for the Terraform project that creates a central KMS key in one AWS account and an S3 bucket plus Lambda in another account, with the Lambda using the cross-account key to encrypt data in S3.

## Contents

| Document | Description |
|----------|-------------|
| [Architecture](architecture.md) | Design overview, data flow, and component diagram |
| [Deployment](deployment.md) | Step-by-step deployment for Account 1 and Account 2 |
| [Configuration](configuration.md) | Variables, Terraform outputs, and environment details |
| [Security](security.md) | IAM, KMS key policy, and security best practices |
| [Troubleshooting](troubleshooting.md) | Common issues and how to resolve them |

## Quick links

- **Project root:** [../README.md](../README.md)
- **Account 1 (KMS):** `../account1/`
- **Account 2 (S3 + Lambda):** `../account2/`
