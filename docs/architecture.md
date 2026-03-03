# Architecture

## Overview

This solution uses two AWS accounts:

- **Shared services account:** Owns a customer-managed KMS key and allows the application account to use it.
- **Application account:** Hosts an S3 bucket and a Lambda function. The Lambda writes objects to S3; S3 encrypts them using the shared services KMS key (SSE-KMS).

Encryption is performed by S3 at rest using the cross-account key. The Lambda only needs permission to call KMS (e.g. `GenerateDataKey`) and to write to the bucket; S3 uses the key according to the bucket’s default encryption settings.

## High-level diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  Shared services account                                                    │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │  KMS Key (customer-managed)                                           │  │
│  │  • Key policy allows application account to use key                    │  │
│  │  • Alias: alias/cross-account-s3-encryption                           │  │
│  │  • Key rotation enabled                                                │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
                                        │
                        key policy allows application account
                                        │
                                        ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  Application account                                                        │
│  ┌─────────────────────┐     PutObject (SSE-KMS)     ┌───────────────────┐  │
│  │  Lambda Function    │ ──────────────────────────► │  S3 Bucket        │  │
│  │  • IAM role         │   (S3 uses shared services    │  • Default enc:   │  │
│  │  • S3 + KMS perms   │    key for encryption)        │    aws:kms        │  │
│  └─────────────────────┘                              │  • Key = shared   │  │
│                                                       │    services      │  │
│                                                       └───────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Components

### Shared services account

| Resource | Purpose |
|----------|---------|
| **KMS key** | Customer-managed key used as the SSE-KMS key for the S3 bucket in the application account. |
| **Key policy** | Grants shared services root full access and application account root limited use (Decrypt, GenerateDataKey, DescribeKey). |
| **KMS alias** | Human-readable alias for the key (`alias/cross-account-s3-encryption`). |

### Application account

| Resource | Purpose |
|----------|---------|
| **S3 bucket** | Holds objects; default encryption is SSE-KMS with the shared services key. |
| **Lambda function** | Invoked to write a test object; uses default bucket encryption (no client-side crypto). |
| **Lambda IAM role** | Permissions for CloudWatch Logs, S3 (PutObject/GetObject/ListBucket), and KMS (use of the cross-account key). |

## Data flow (Lambda put object)

1. Invoker calls the Lambda in the application account.
2. Lambda runs under its IAM role (application account).
3. Lambda calls `s3.put_object()` with optional `ServerSideEncryption=aws:kms` and `SSEKMSKeyId=<shared services key ARN>`.
4. S3 uses the bucket’s default SSE-KMS key (shared services key) and calls KMS in the shared services account to generate a data key.
5. KMS in the shared services account checks the key policy; the caller is in the application account, which is allowed → data key is returned.
6. S3 encrypts the object with that data key and stores it in the bucket (application account).

All encryption/decryption of object data is done by S3 and KMS; the Lambda only triggers the write.

## Why cross-account KMS?

- **Centralized key control:** The shared services account (e.g. security/audit) owns the key and key policy.
- **Separation of duties:** Data lives in the application account; key management stays in the shared services account.
- **Audit and compliance:** CloudTrail in the shared services account records key usage; you can restrict who can use the key via key policy and IAM in the application account.
