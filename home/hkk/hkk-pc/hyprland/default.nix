pair:

{
  imports = [
    ./volume.nix
    (import ./workspaces.nix pair)
  ];
}
