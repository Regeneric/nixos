{ lib, ... }:

{
  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];

      auto-optimise-store = lib.mkDefault false;
    };

    optimise = {
      automatic  = lib.mkDefault true;
      dates      = lib.mkDefault [ "weekly" ];
      persistent = lib.mkDefault true;
    };

    gc = {
      automatic = lib.mkDefault false;
    };
  };
}
