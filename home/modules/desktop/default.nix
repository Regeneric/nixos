{ config, lib, ... }:

{
  imports = [
    ./plasma
    ./hyprland

    ./kwallet.nix
  ];

  # Remove obsolete Home Manager symlinks before Plasma writes its configuration.
  home.activation.preparePlasmaConfig = lib.mkIf config.programs.plasma.enable (
    lib.hm.dag.entryBetween [ "configure-plasma" ] [ "linkGeneration" ] ":"
  );
}