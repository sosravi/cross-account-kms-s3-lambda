"""
Lambda: puts a test object into S3 with server-side encryption using
the cross-account KMS key (shared services). S3 uses the bucket's default
SSE-KMS configuration, which uses the provided KMS key.
"""

import json
import os
from datetime import datetime

import boto3


def handler(event, context):
    bucket = os.environ["BUCKET_NAME"]
    kms_key_arn = os.environ.get("KMS_KEY_ARN")

    s3 = boto3.client("s3")
    key = f"test/encrypted-{context.aws_request_id}.json"
    body = json.dumps({
        "message": "Encrypted by Lambda using cross-account KMS key",
        "timestamp": datetime.utcnow().isoformat() + "Z",
        "request_id": context.aws_request_id,
    }).encode("utf-8")

    put_params = {
        "Bucket": bucket,
        "Key": key,
        "Body": body,
        "ContentType": "application/json",
    }
    if kms_key_arn:
        put_params["ServerSideEncryption"] = "aws:kms"
        put_params["SSEKMSKeyId"] = kms_key_arn

    s3.put_object(**put_params)

    return {
        "statusCode": 200,
        "body": json.dumps({
            "bucket": bucket,
            "key": key,
            "kms_key_arn": kms_key_arn,
            "message": "Object stored with SSE-KMS using cross-account key",
        }),
    }
