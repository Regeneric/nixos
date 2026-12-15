{ lib, ... }:

{
  services.unbound = {
    enable                = lib.mkDefault true;
    resolveLocalQueries   = lib.mkDefault false;
    enableRootTrustAnchor = lib.mkDefault true;

    settings = {
      server = {
        interface = [ "127.0.0.1" ];
        port      = lib.mkDefault 5335;

        access-control = [
          "127.0.0.0/8 allow"
        ];

        do-ip4                 = lib.mkDefault true;
        do-ip6                 = lib.mkDefault false;
        do-udp                 = lib.mkDefault true;
        do-tcp                 = lib.mkDefault true;
        hide-identity          = lib.mkDefault true;
        hide-version           = lib.mkDefault true;
        harden-glue            = lib.mkDefault true;
        harden-dnssec-stripped = lib.mkDefault true;
        prefetch               = lib.mkDefault true;
      };

      forward-zone = lib.mkDefault [
        {
          name                 = ".";
          forward-tls-upstream = true;
          forward-first        = false;

          forward-addr = [
            "1.1.1.1@853#one.one.one.one"
            "1.0.0.1@853#one.one.one.one"
          ];
        }
      ];
    };
  };
}
