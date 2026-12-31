{
  pkgs,
  nixPackage,
  systemdPackage,
  keep,
  minimum,
  freePercent,
}:

pkgs.writeShellApplication {
  name = "hkk-rebuild";

  runtimeInputs = [
    nixPackage
    systemdPackage
    pkgs.snapper
    pkgs.btrfs-progs
    pkgs.git
    pkgs.jq
    pkgs.coreutils
    pkgs.util-linux
  ];

  excludeShellChecks = [ "SC2016" ];

  text = ''
    export HKK_KEEP=${toString keep}
    export HKK_MIN_KEEP=${toString minimum}
    export HKK_FREE=${toString freePercent}

    case "''${1-}" in
      build|dry-build|dry-run|dry-activate|edit|repl|list-generations|build-image|build-vm|build-vm-with-bootloader)
        exec /run/current-system/sw/bin/nixos-rebuild "$@"
        ;;

      ""|help|-h|--help)
        cat <<'HELP'
    hkk-rebuild ACTION [OPTIONS]

    Native operations (no snapshots):
      build
      dry-build
      dry-run
      dry-activate
      edit
      repl
      list-generations
      build-image
      build-vm
      build-vm-with-bootloader

    Transactional operations:
      switch|boot|test --flake PATH#HOST
      rollback UUID pre|post [switch|boot]
      recover UUID finish|abandon
      list
      status [UUID]
      protect|unprotect UUID
      cleanup [--drop UUID]
      gc

    Data rollback for the next boot:
      hkk-restore --help
    HELP
        exit 0
        ;;

      switch|boot|test|rollback|recover|list|status|protect|unprotect|cleanup|gc|guard|boot-complete|cleanup-auto)
        ;;

      *)
        printf 'Unknown action: %s\nUse hkk-rebuild --help\n' "$1" >&2
        exit 2
        ;;
    esac
  '' + builtins.readFile ./hkk-rebuild.sh + "\n" + builtins.readFile ./history.sh;
}