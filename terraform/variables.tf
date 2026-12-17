variable "name" {
  description = "Name prefix for all resources."
  type        = string
  default     = "umami"
}

variable "region" {
  description = "AWS region for the instance and backup bucket."
  type        = string
  default     = "us-east-2"
}

variable "availability_zone" {
  description = "Lightsail availability zone. Defaults to the region's \"a\" zone."
  type        = string
  default     = null
}

variable "bundle_id" {
  description = "Lightsail plan. small_3_0 is 2 GB RAM / 2 vCPU / 60 GB SSD."
  type        = string
  default     = "small_3_0"
}

variable "blueprint_id" {
  description = "Lightsail OS image."
  type        = string
  default     = "ubuntu_24_04"
}

variable "ssh_public_key" {
  description = "SSH public key installed for the ubuntu user."
  type        = string
}

variable "ssh_allowed_cidrs" {
  description = "IPv4 CIDRs allowed to SSH in. Keep this to your own addresses."
  type        = list(string)
}

variable "ssh_allowed_ipv6_cidrs" {
  description = "IPv6 CIDRs allowed to SSH in."
  type        = list(string)
  default     = []
}

variable "repo_url" {
  description = "Git repository cloned to /opt/umami on first boot."
  type        = string
  default     = "https://github.com/nic-southern/umami-aws.git"
}

variable "repo_ref" {
  description = "Branch or tag checked out on first boot."
  type        = string
  default     = "main"
}

variable "enable_auto_snapshots" {
  description = "Daily Lightsail snapshots of the whole instance, on top of the S3 database dumps."
  type        = bool
  default     = true
}

variable "auto_snapshot_time" {
  description = "UTC time (HH:00) for the daily Lightsail snapshot."
  type        = string
  default     = "09:00"
}

variable "backup_retention_days" {
  description = "Days to keep database dumps in S3."
  type        = number
  default     = 30
}

variable "hostname" {
  description = "Public hostname for Umami, e.g. s.example.com."
  type        = string
}

variable "cloudflare_zone" {
  description = "Cloudflare zone (apex domain) that holds the hostname, e.g. example.com."
  type        = string
}
