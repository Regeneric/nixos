{ config, lib, ... }:

let
  domains = [
    # "example.com"
    # "api.example.com"
    # "cdn.example.org"
  ];
in
{
  environment.etc."pihole-whitelist.txt".text = ''
    # Managed by NixOS
    ${lib.concatStringsSep "\n" domains}
  '';

  services.pihole-ftl.lists = lib.mkDefault [
    {
      url         = "file:///etc/pihole-whitelist.txt";
      type        = "allow";
      enabled     = true;
      description = "NixOS domain whitelist";
    }
  ];

  systemd.services.pihole-ftl-setup = {
    restartTriggers = [
      config.environment.etc."pihole-whitelist.txt".source
    ];

    serviceConfig.RemainAfterExit = true;
  };
}
