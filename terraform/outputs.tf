output "url" {
  description = "Umami URL."
  value       = "https://${var.hostname}"
}

output "public_ipv4" {
  description = "Static IPv4 address (the A record points here)."
  value       = aws_lightsail_static_ip.this.ip_address
}

output "public_ipv6" {
  description = "IPv6 address (the AAAA record points here)."
  value       = try(aws_lightsail_instance.this.ipv6_addresses[0], null)
}

output "ssh" {
  description = "SSH command for the instance."
  value       = "ssh ubuntu@${aws_lightsail_static_ip.this.ip_address}"
}

output "backup_bucket" {
  description = "BACKUP_S3_BUCKET for .env."
  value       = aws_s3_bucket.backups.id
}

output "backup_region" {
  description = "AWS_REGION for .env."
  value       = var.region
}

output "backup_access_key_id" {
  description = "AWS_ACCESS_KEY_ID for .env."
  value       = aws_iam_access_key.backup.id
}

output "backup_secret_access_key" {
  description = "AWS_SECRET_ACCESS_KEY for .env. Read with: terraform output -raw backup_secret_access_key"
  value       = aws_iam_access_key.backup.secret
  sensitive   = true
}
