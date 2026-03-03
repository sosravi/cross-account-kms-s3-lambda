output "bucket_name" {
  description = "S3 bucket name"
  value       = aws_s3_bucket.encrypted.id
}

output "bucket_arn" {
  description = "S3 bucket ARN"
  value       = aws_s3_bucket.encrypted.arn
}

output "lambda_function_name" {
  description = "Lambda function name (invoke to put encrypted object)"
  value       = aws_lambda_function.put_encrypted.function_name
}

output "lambda_function_arn" {
  description = "Lambda function ARN"
  value       = aws_lambda_function.put_encrypted.arn
}

output "lambda_role_arn" {
  description = "Lambda execution role ARN (used in shared services key policy if using role-based allow)"
  value       = aws_iam_role.lambda.arn
}
