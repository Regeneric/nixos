cfg:

rec {
  zone    = "itcrowd.net.pl";
  domain  = "keep.${zone}";
  scheme  = if cfg.https then "https" else "http";
  baseURL = "${scheme}://${domain}";
  address = "127.0.0.1";
  port    = 3000;
}