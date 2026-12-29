cfg:

rec {
  zone   = "itcrowd.net.pl";
  domain = "bridge.${zone}";
  port   = if cfg.https then 443 else 80;
}