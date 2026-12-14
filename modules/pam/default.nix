{ config, lib, ... }:

let
  autologin = config.security.pam.services.sddm-autologin;
in
{
  imports = [
    ./admin-password.nix
    ./fingerprint.nix
    ./u2f.nix
  ];

  config = lib.mkIf (
    config.services.desktopManager.plasma6.enable &&
    config.services.displayManager.sddm.enable    &&
    config.services.displayManager.autoLogin.enable
  ) {
    systemd.services.display-manager.serviceConfig.KeyringMode = "inherit";
    
    security.pam.services.sddm-autologin.rules.auth = {
      systemd_loadkey = {
        order      = autologin.rules.auth.permit.order + 10;
        control    = "optional";
        modulePath = "${config.systemd.package}/lib/security/pam_systemd_loadkey.so";
      };

      kwallet = {
        order      = autologin.rules.auth.permit.order + 20;
        control    = "optional";
	modulePath = "${config.security.pam.services.login.kwallet.package}/lib/security/pam_kwallet5.so";
      };
    };
  };
}
