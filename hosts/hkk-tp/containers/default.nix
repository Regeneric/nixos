{
  imports = [
    ./beszel.nix
    # ./karakeep.nix  # Requires host secrets and an archive mount.
    ./pihole.nix
    ./searxng.nix
  ];
}
