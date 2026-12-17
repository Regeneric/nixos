{
  imports = [
    ./btrfs.nix
    ./mounts.nix
    ./snapshots.nix
    ./swap.nix

    ./luks
    ./smart
  ];
}
