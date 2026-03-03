# Architecture

## Overview

This solution uses two AWS accounts:

- **Account 1 (central):** Owns a customer-managed KMS key and allows Account 2 to use it.
- **Account 2:** Hosts an S3 bucket and a Lambda function. The Lambda writes objects to S3; S3 encrypts them using Account 1’s KMS key (SSE-KMS).

Encryption is performed by S3 at rest using the cross-account key. The Lambda only needs permission to call KMS (e.g. `GenerateDataKey`) and to write to the bucket; S3 uses the key according to the bucket’s default encryption settings.

## High-level diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  Account 1 (Central)                                                        │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │  KMS Key (customer-managed)                                           │  │
│  │  • Key policy allows Account 2 to use key                              │  │
│  │  • Alias: alias/cross-account-s3-encryption                           │  │
│  │  • Key rotation enabled                                                │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
                                        │
                        key policy allows Account 2
                                        │
                                        ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  Account 2 (Consumer)                                                       │
│  ┌─────────────────────┐     PutObject (SSE-KMS)     ┌───────────────────┐  │
│  │  Lambda Function    │ ──────────────────────────► │  S3 Bucket        │  │
│  │  • IAM role         │   (S3 uses Account 1 key     │  • Default enc:   │  │
│  │  • S3 + KMS perms   │    for encryption)           │    aws:kms        │  │
│  └─────────────────────┘                              │  • Key = Account 1│  │
│                                                       └───────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Components

### Account 1

| Resource | Purpose |
|----------|---------|
| **KMS key** | Customer-managed key used as the SSE-KMS key for the S3 bucket in Account 2. |
| **Key policy** | Grants Account 1 root full access and Account 2 root limited use (Decrypt, GenerateDataKey, DescribeKey). |
| **KMS alias** | Human-readable alias for the key (`alias/cross-account-s3-encryption`). |

### Account 2

| Resource | Purpose |
|----------|---------|
| **S3 bucket** | Holds objects; default encryption is SSE-KMS with Account 1’s key. |
| **Lambda function** | Invoked to write a test object; uses default bucket encryption (no client-side crypto). |
| **Lambda IAM role** | Permissions for CloudWatch Logs, S3 (PutObject/GetObject/ListBucket), and KMS (use of the cross-account key). |

## Data flow (Lambda put object)

1. Invoker calls the Lambda in Account 2.
2. Lambda runs under its IAM role (Account 2).
3. Lambda calls `s3.put_object()` with optional `ServerSideEncryption=aws:kms` and `SSEKMSKeyId=<Account 1 key ARN>`.
4. S3 uses the bucket’s default SSE-KMS key (Account 1’s key) and calls KMS in Account 1 to generate a data key.
5. KMS in Account 1 checks the key policy; the caller is in Account 2, which is allowed → data key is returned.
6. S3 encrypts the object with that data key and stores it in the bucket (Account 2).

All encryption/decryption of object data is done by S3 and KMS; the Lambda only triggers the write.

## Why cross-account KMS?

- **Centralized key control:** One account (e.g. security/audit) owns the key and key policy.
- **Separation of duties:** Data lives in Account 2; key management stays in Account 1.
- **Audit and compliance:** CloudTrail in Account 1 records key usage; you can restrict who can use the key via key policy and IAM in Account 2.
