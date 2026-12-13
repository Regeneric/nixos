{ config, lib, pkgs, ... }:

{
  programs = {
    bash.enable    = lib.mkDefault true;
    zsh.enable     = lib.mkDefault true;
    nushell.enable = lib.mkDefault true;
  };

  sops.secrets = {
    hkk-password.neededForUsers  = true;
    root-password.neededForUsers = true;
  };

  users = {
    mutableUsers = lib.mkDefault false;

    users = {
      root = {
        shell              = config.users.users.hkk.shell;    # It uses the same shell as `hkk` users
        hashedPasswordFile = config.sops.secrets.root-password.path;
      };

      hkk = {
        isNormalUser       = true;
        description        = lib.mkDefault "hkk";
        extraGroups        = lib.mkDefault [ "networkmanager" "wheel" ];
        useDefaultShell    = false;
        shell              = lib.mkDefault pkgs.zsh;
        hashedPasswordFile = config.sops.secrets.hkk-password.path;
      };
    };
  };
}
