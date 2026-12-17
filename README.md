# umami-aws

Self-hosted [Umami](https://umami.is) analytics on a single AWS Lightsail instance, managed with Terraform.

- **Infra (Terraform):** Lightsail 2 GB instance (Ubuntu 24.04), static IP, firewall, Cloudflare A/AAAA records, daily Lightsail snapshots, a private S3 bucket for database dumps and a write-only IAM key for the server.
- **App (Docker Compose):** Umami, Postgres 15 and Caddy, which gets the TLS certificate from Let's Encrypt.
- **Backups:** a systemd timer runs `pg_dump` nightly and streams it to S3. Dumps expire after 30 days.

Expected cost is about $12 a month for the instance, plus cents for snapshots and S3.

## Layout

```
terraform/            Lightsail instance, static IP, ports, Cloudflare DNS, S3 bucket, backup IAM user
docker-compose.yml    caddy + umami + db
Caddyfile             TLS, security headers, login IP allowlist
scripts/backup.sh     pg_dump -> S3
scripts/restore.sh    restore a dump into the running db
systemd/              nightly backup timer
.env.example          every setting the server needs
```

## 1. Provision

```sh
cd terraform
cp terraform.tfvars.example terraform.tfvars   # hostname, zone, SSH key and IP
cp backend.tf.example backend.tf               # optional, recommended: remote state
export CLOUDFLARE_API_TOKEN=...                # Zone:Read + DNS:Edit on the zone
terraform init
terraform apply
```

The state holds the backup user's secret key, so keep it in a private, encrypted backend rather than a laptop or this repo.

First boot installs Docker, turns on unattended security upgrades, adds 2 GB of swap, clones this repo to `/opt/umami` and enables the backup timer. It takes a few minutes.

## 2. DNS

Terraform creates `A` and `AAAA` records for `hostname` in the Cloudflare zone. They are **DNS only** (grey cloud) so Caddy can get its certificate and see real client IPs. Don't switch them to proxied, or the login allowlist will see Cloudflare's IPs instead of yours.

## 3. Configure and start

```sh
cp .env.example .env
# fill in: domain, three secrets (openssl rand -hex 32),
# ADMIN_ALLOWED_IPS and the backup values from `terraform output`
terraform -chdir=terraform output -raw backup_secret_access_key

scp .env ubuntu@<ip>:/opt/umami/.env
ssh ubuntu@<ip>
cd /opt/umami && chmod 600 .env
docker compose up -d
```

Then open `https://<your hostname>`, log in as `admin` / `umami` and **change the password immediately**.

## Adding a site

1. In Umami, go to **Settings → Websites → Add website** and copy the website ID.
2. For your own sites, add the snippet:
   ```html
   <script defer src="https://stats.example.com/script.js" data-website-id="..."></script>
   ```
3. For sites you host for other people, commit a copy of `script.js` into their repo and point it at the instance, so a compromise of this server can't run code on their site:
   ```html
   <script defer src="/umami.js" data-host-url="https://stats.example.com" data-website-id="..."></script>
   ```
   Re-copy the script when you upgrade Umami. Give the owner a share link (**Website → Share**) rather than a login.

## Access control

Caddy returns 404 for `/login` and `/api/auth/*` unless the request comes from `ADMIN_ALLOWED_IPS`. The tracker endpoints and share links stay public. Change the list in `.env` and run `docker compose up -d caddy`.

SSH is only open to `ssh_allowed_cidrs` in Terraform.

## Upgrades

- **OS:** security updates install automatically and reboot at 10:00 UTC when needed.
- **Umami:** set `UMAMI_VERSION` in `.env` to a release version without the "v" (e.g. `3.5.1`), then `docker compose pull && docker compose up -d`. Database migrations run on start. Take a backup first.
- **Postgres major version:** dump, stop, remove the `umami-db-data` volume, bump the image, start and restore.

## Backups and restore

Run a backup by hand: `sudo systemctl start umami-backup && journalctl -u umami-backup -n 20`.

The server's key can only write, so download dumps with your own AWS credentials:

```sh
aws s3 ls s3://<bucket>/postgres/
aws s3 cp s3://<bucket>/postgres/umami-<timestamp>.dump .
scp umami-<timestamp>.dump ubuntu@<ip>:/tmp/
ssh ubuntu@<ip> 'cd /opt/umami && scripts/restore.sh /tmp/umami-<timestamp>.dump'
```

Lightsail also keeps daily whole-instance snapshots (`enable_auto_snapshots`) for a full rollback.
