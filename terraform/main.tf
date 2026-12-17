locals {
  availability_zone = coalesce(var.availability_zone, "${var.region}a")
}

data "aws_caller_identity" "current" {}

# --- Instance -----------------------------------------------------------

resource "aws_lightsail_key_pair" "this" {
  name       = "${var.name}-key"
  public_key = var.ssh_public_key
}

resource "aws_lightsail_instance" "this" {
  name              = var.name
  availability_zone = local.availability_zone
  blueprint_id      = var.blueprint_id
  bundle_id         = var.bundle_id
  key_pair_name     = aws_lightsail_key_pair.this.name
  ip_address_type   = "dualstack"

  # Bootstraps Docker and clones this repo. Holds no secrets: user data is
  # visible in the console, so .env is copied over SSH afterwards.
  #
  # Lightsail prepends its own /bin/sh lines to user data, so the template's
  # #!/bin/bash shebang is ignored and dash chokes on `set -o pipefail`.
  # Write the script to disk and run it with bash explicitly.
  user_data = join("\n", [
    "cat > /usr/local/sbin/umami-bootstrap.sh <<'UMAMI_BOOTSTRAP_EOF'",
    templatefile("${path.module}/user_data.sh.tftpl", {
      repo_url = var.repo_url
      repo_ref = var.repo_ref
    }),
    "UMAMI_BOOTSTRAP_EOF",
    "exec bash /usr/local/sbin/umami-bootstrap.sh",
    "",
  ])

  dynamic "add_on" {
    for_each = var.enable_auto_snapshots ? [1] : []
    content {
      type          = "AutoSnapshot"
      snapshot_time = var.auto_snapshot_time
      status        = "Enabled"
    }
  }

  lifecycle {
    # Changing user data would replace the instance and its database.
    ignore_changes = [user_data]
  }
}

resource "aws_lightsail_static_ip" "this" {
  name = "${var.name}-ip"
}

resource "aws_lightsail_static_ip_attachment" "this" {
  static_ip_name = aws_lightsail_static_ip.this.name
  instance_name  = aws_lightsail_instance.this.name
}

resource "aws_lightsail_instance_public_ports" "this" {
  instance_name = aws_lightsail_instance.this.name

  port_info {
    protocol   = "tcp"
    from_port  = 22
    to_port    = 22
    cidrs      = var.ssh_allowed_cidrs
    ipv6_cidrs = var.ssh_allowed_ipv6_cidrs
  }

  port_info {
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }

  port_info {
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }

  # HTTP/3
  port_info {
    protocol   = "udp"
    from_port  = 443
    to_port    = 443
    cidrs      = ["0.0.0.0/0"]
    ipv6_cidrs = ["::/0"]
  }
}

# --- Backup bucket ------------------------------------------------------

resource "aws_s3_bucket" "backups" {
  bucket_prefix = "${var.name}-backups-"
}

resource "aws_s3_bucket_public_access_block" "backups" {
  bucket                  = aws_s3_bucket.backups.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "backups" {
  bucket = aws_s3_bucket.backups.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "backups" {
  bucket = aws_s3_bucket.backups.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket     = aws_s3_bucket.backups.id
  depends_on = [aws_s3_bucket_versioning.backups]

  rule {
    id     = "expire-old-dumps"
    status = "Enabled"
    filter {}

    expiration {
      days = var.backup_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

# --- Backup credentials -------------------------------------------------
# Lightsail instances can't take an IAM role, so the server gets a key that
# can only write new objects: it can't read, list or delete old backups.

resource "aws_iam_user" "backup" {
  name = "${var.name}-backup-writer"
}

data "aws_iam_policy_document" "backup" {
  statement {
    sid       = "WriteDumpsOnly"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.backups.arn}/*"]
  }
}

resource "aws_iam_user_policy" "backup" {
  name   = "${var.name}-backup-put"
  user   = aws_iam_user.backup.name
  policy = data.aws_iam_policy_document.backup.json
}

resource "aws_iam_access_key" "backup" {
  user = aws_iam_user.backup.name
}
