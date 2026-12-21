{ self, system ? "x86_64-linux" }:

let
  pkgs = self.inputs.nixpkgs.legacyPackages.${system};
  inherit (pkgs) lib;
  targets = lib.filterAttrs (_: platform: platform == system) (import ./targets.nix);
in
pkgs.writeShellApplication {
  name = "hkk-install";
  runtimeInputs = with pkgs; [
    coreutils util-linux jq gnugrep age sops nix nixos-install bash git
  ] ++ lib.optionals (system == "x86_64-linux") [
    pkgs.gnused pkgs.sbctl pkgs.sbsigntool pkgs.systemd
  ];

  text = ''
    platform=${lib.escapeShellArg system}
    hosts=( ${lib.escapeShellArgs (builtins.attrNames targets)} )
    source=${lib.escapeShellArg self.outPath}
    revision=${lib.escapeShellArg (self.rev or "")}
  '' + builtins.readFile ./install.sh;
}
