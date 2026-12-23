# LP（GitHub Pages）の独自ドメイン。
# Proxied にすると GitHub が DNS を検証できず、HTTPS 証明書の発行・更新に失敗しうるため DNS only にする。
resource "cloudflare_dns_record" "site" {
  zone_id = var.zone_id
  name    = "umalog.neko3cs.net"
  type    = "CNAME"
  content = "neko3cs.github.io"
  proxied = false
  ttl     = 1
  comment = "GitHub Pages for neko3cs/umalog"
}
