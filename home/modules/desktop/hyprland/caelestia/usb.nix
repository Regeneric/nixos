{ config, lib, osConfig, pkgs, ... }:

let
  cfg = config.programs.caelestia;
  python = pkgs.python3.withPackages (p: [ p.pygobject3 ]);
  helper = pkgs.writeShellScript "caelestia-usb" ''
    export GI_TYPELIB_PATH="${lib.makeSearchPath "lib/girepository-1.0" [ pkgs.glib.out pkgs.udisks ]}"
    export PATH="${lib.makeBinPath [ pkgs.zenity pkgs.thunar pkgs.libnotify ]}:$PATH"
    exec ${python}/bin/python3 -sB ${./usb.py}
  '';
in
{
  options.programs.caelestia.usb.enable = lib.mkEnableOption "USB storage in Caelestia" // {
    default = cfg.peripherals.enable && osConfig.services.udisks2.enable;
  };

  config = lib.mkIf (cfg.enable && cfg.usb.enable) {
    assertions = [{
      assertion = cfg.peripherals.enable && osConfig.services.udisks2.enable;
      message = "Caelestia USB requires the peripherals island and UDisks2.";
    }];

    programs.caelestia.extraShellPatches = lib.mkOrder 1700 [
      (pkgs.replaceVars ../../../../../patches/caelestia/usb.patch { inherit helper; })
    ];
  };
}