{ self, system ? "x86_64-linux" }:

let
  pkgs = self.inputs.nixpkgs.legacyPackages.${system};
  inherit (pkgs) lib;
  targets = lib.filterAttrs (_: platform: platform == system) (import ./targets.nix);

  installer = {
    name = "hkk-install";
    runtimeInputs = with pkgs; [
      coreutils util-linux jq gnugrep age sops nix nixos-install bash git
    ] ++ lib.optionals (system == "x86_64-linux") [
      pkgs.gnused pkgs.sbctl pkgs.sbsigntool pkgs.systemd
    ];
  };

  script = sourceConfig: ''
    platform=${lib.escapeShellArg system}
    hosts=( ${lib.escapeShellArgs (builtins.attrNames targets)} )
  '' + sourceConfig + builtins.readFile ./install.sh;
in
pkgs.writeShellApplication (installer // {
  text = script ''
    source=${lib.escapeShellArg self.outPath}
    revision=${lib.escapeShellArg (self.rev or "")}
  '';

  # Keep the VM's flake snapshot and revision out of the installation ISO.
  passthru.vm = pkgs.writeShellApplication (installer // {
    text = script ''
      source=/run/hkk-source/nixos
      if [[ -d $source ]]; then
        revision=$(< /run/hkk-source/revision)
      fi
    '';
  });

  passthru.vmSource = pkgs.runCommandLocal "hkk-install-source" {} ''
    mkdir "$out"
    cp -R -- ${self.outPath} "$out/nixos"
    printf '%s\n' ${lib.escapeShellArg (self.rev or "")} > "$out/revision"
  '';
})
