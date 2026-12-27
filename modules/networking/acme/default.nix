{ config, lib, ... }:

let
  cfg = config.networking.acme;

  zones        = removeAttrs cfg [ "enable" ];
  zonesEnabled = lib.any (zone: zone.enable) (lib.attrValues zones);
in
{
  imports = [
    ./itcrowd.net.pl.nix
  ];

  options.networking.acme.enable = lib.mkEnableOption "ACME certificate management";

  config = lib.mkMerge [
    (lib.mkIf zonesEnabled {
      networking.acme.enable = lib.mkOverride 90 true;

      assertions = [
        {
          assertion = cfg.enable;
          message   = "Enabled ACME zones require networking.acme.enable.";
        }
      ];
    })

    (lib.mkIf cfg.enable {
      security.acme.acceptTerms = lib.mkDefault true;
    })
  ];
}