{ config, lib, ... }:

let
  sudo   = config.security.pam.services.sudo;
  su     = config.security.pam.services.su;
  login  = config.security.pam.services.login;
  kde    = config.security.pam.services.kde;
  polkit = config.security.pam.services.polkit-1;

  auth_order = service: {
    u2f = {
      enable  = lib.mkDefault true;
      control = "sufficient";
    };

    # Ask for FIDO key only when password is correct
    rules.auth = lib.mkIf service.u2f.enable {
      unix.control = lib.mkForce "requisite";
      u2f.order    = service.rules.auth.unix.order + 10;
      deny.order   = service.rules.auth.u2f.order  + 10;
    };
  };
in
{
  security.pam.u2f = {
    control = lib.mkDefault "required";
    settings = {
      authfile = lib.mkDefault "/etc/u2f-mappings";
      origin   = lib.mkDefault "pam://nixos-hkk";
      appid    = lib.mkDefault "pam://nixos-hkk";
      cue      = lib.mkDefault true;
    };
  };

  environment.etc."u2f-mappings" = {
    source = ../../secrets/u2f-mappings;
    mode   = "0444";
  };
}
