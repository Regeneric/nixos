{ pkgs, profile }:

let
  common   = import ./profiles/common.nix { inherit pkgs; };
  selected = import profile { inherit pkgs; };
  settings = pkgs.lib.recursiveUpdate common.userSettings selected.userSettings;
  json5    = pkgs.python3Packages.toPythonApplication pkgs.python3Packages.json5;

  editor = pkgs.vscode-with-extensions.override {
    vscode           = pkgs.vscodium;
    vscodeExtensions = common.extensions ++ selected.extensions;
  };
in
pkgs.writeShellApplication {
  name          = "codium";
  runtimeInputs = [ pkgs.coreutils pkgs.diffutils pkgs.jq json5 ];
  text          = builtins.readFile ./codium.sh;

  runtimeEnv = {
    CODIUM_BIN      = "${editor}/bin/codium";
    CODIUM_PROFILE  = selected.name;
    CODIUM_SETTINGS = pkgs.writeText "codium-${selected.name}.json" (builtins.toJSON settings);
    CODIUM_TASKS    = if selected ? tasks then
      pkgs.writeText "codium-${selected.name}-tasks.json" (builtins.toJSON {
        version = "2.0.0";
        tasks   = selected.tasks;
      })
    else "";
  };
}