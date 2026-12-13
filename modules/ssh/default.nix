{ lib, ... }:

{
  imports = [
    ./keys.nix
  ];

  services.openssh = {
    enable = lib.mkDefault false;

    settings = {
      AuthenticationMethods        = lib.mkDefault "publickey";
      PubkeyAuthentication         = lib.mkDefault true;
      PasswordAuthentication       = lib.mkDefault false;
      KbdInteractiveAuthentication = lib.mkDefault false;
    };
  };
}
