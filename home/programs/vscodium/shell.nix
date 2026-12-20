{ pkgs, extraExtensions ? [ ] }:

let
  common = import ./common.nix { inherit pkgs; };
  nix    = import ./nix.nix { inherit pkgs; };

  editor = pkgs.vscode-with-extensions.override {
    vscode           = pkgs.vscodium;
    vscodeExtensions = common ++ nix ++ extraExtensions;
  };

  launcher = pkgs.writeShellApplication {
    name                  = "codium";
    runtimeInputs         = [ pkgs.coreutils ];
    runtimeEnv.CODIUM_BIN = "${editor}/bin/codium";
    text                  = builtins.readFile ./codium.sh;
  };
in
pkgs.mkShellNoCC {
  packages = [ launcher ];
}
