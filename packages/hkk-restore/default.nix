{ pkgs }:

let
  # Inline the local Bash sources so the installed command is self-contained.
  modules = [
    ./output.sh
    ./devices.sh
    ./session.sh
    ./journal.sh
    ./reconcile.sh
    ./snapshots.sh
    ./validation.sh
    ./store.sh
    ./raspberry-pi.sh
    ./bootloader.sh
    ./archive.sh
    ./undo.sh
    ./transaction.sh
  ];
  script = builtins.readFile ./hkk-restore.sh;
  includes = map (file: ''source "$scriptDir/${baseNameOf file}"'' + "\n") modules;
in
pkgs.writeShellApplication {
  name = "hkk-restore";

  runtimeInputs = with pkgs; [
    coreutils
    diffutils
    findutils
    util-linux
    gnugrep
    jq
    xmlstarlet
    btrfs-progs
    cryptsetup
    nix
    openssl
    bubblewrap
    sbsigntool
  ];

  excludeShellChecks = [ "SC2016" ];

  text =
    assert builtins.all (line: pkgs.lib.hasInfix line script) includes;
    builtins.replaceStrings
      ([ (''scriptDir=$(dirname -- "$(realpath -- "$0")")'' + "\n") ] ++ includes)
      ([ "" ] ++ map builtins.readFile modules)
      script;
}
