# Both the live Disko plan and nixos-install evaluate the verified checkout.
let
  flake = builtins.getFlake ("git+file://" + toString ../..);
in
import ./initial.nix flake
