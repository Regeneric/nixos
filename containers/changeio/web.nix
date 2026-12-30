cfg:

rec {
  zone    = "itcrowd.net.pl";
  domain  = "changeio.${zone}";
  port    = if cfg.https then 443 else 80;
  scheme  = if cfg.https then "https" else "http";
  baseURL = "${scheme}://${domain}";
}