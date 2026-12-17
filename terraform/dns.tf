# The instance is dualstack, so it always has an IPv6 address.
# DNS-only records (not proxied) so Caddy can get its certificate and see
# real visitor IPs for the login allowlist.

data "cloudflare_zone" "this" {
  filter = {
    name = var.cloudflare_zone
  }
}

resource "cloudflare_dns_record" "ipv4" {
  zone_id = data.cloudflare_zone.this.zone_id
  name    = var.hostname
  type    = "A"
  content = aws_lightsail_static_ip.this.ip_address
  ttl     = 300
  proxied = false
  comment = "Umami on Lightsail (managed by Terraform)"
}

resource "cloudflare_dns_record" "ipv6" {
  zone_id = data.cloudflare_zone.this.zone_id
  name    = var.hostname
  type    = "AAAA"
  content = aws_lightsail_instance.this.ipv6_addresses[0]
  ttl     = 300
  proxied = false
  comment = "Umami on Lightsail (managed by Terraform)"
}
