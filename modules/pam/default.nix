{ config, lib, ... }:

let
  autologin = config.security.pam.services.sddm-autologin;
  cfg       = config.hkk.pam;
  method    = lib.types.enum [ "u2f" "fingerprint" ];

  methods = primary: fallback: {
    primary = lib.mkOption {
      type    = method;
      default = primary;
    };

    fallback = lib.mkOption {
      type    = lib.types.nullOr method;
      default = fallback;
    };
  };

  services = {
    sudo      = "sudo";
    su        = "su";
    polkit    = "polkit-1";
    login     = "login";
    kde       = "kde";
    caelestia = "caelestia";
  };

  isScreenLock       = name: builtins.elem name [ "kde" "caelestia" ];
  allowsPasswordless = name: name == "login" || isScreenLock name;

  uses = policy: methodName:
    policy.primary == methodName || policy.fallback == methodName;

  mkService = name: pamName:
    let
      policy    = cfg.${name};
      service   = config.security.pam.services.${pamName};
      unixOrder = service.rules.auth.unix.order;
      key       = service.u2f.enable;
      finger    = uses policy "fingerprint";
      separate  = isScreenLock name;
    in
    {
      u2f = {
        enable  = lib.mkDefault (uses policy "u2f");
        control = "sufficient";
      };

      fprintAuth        = lib.mkForce (finger && !separate);
      unixAuth          = lib.mkIf (finger && !policy.password && !key) (lib.mkForce false);
      allowNullPassword = lib.mkIf (key || finger) (lib.mkForce false);

      rules.auth = lib.mkIf (key || finger) {
        unix.control = lib.mkIf (name != "caelestia") (lib.mkForce "requisite");
        u2f.order    = lib.mkIf key (unixOrder + 10);
        fprintd = lib.mkIf (finger && !separate) {
          control = lib.mkForce "sufficient";
          order   = lib.mkIf policy.password
            (unixOrder + (if policy.primary == "fingerprint" then 5 else 15));
        };
        deny.order = unixOrder + 20;
      };
    };

  checkService = name: pamName:
    let
      policy = cfg.${name};
      finger = uses policy "fingerprint";
    in
    {
      assertion =
        policy.primary != policy.fallback
        && (policy.password || allowsPasswordless name)
        && (!finger || config.services.fprintd.enable)
        && (!finger || policy.password || policy.primary == "fingerprint")
        && (!isScreenLock name || !finger || !policy.password);
      message = "Invalid hkk.pam.${name} policy for ${pamName}. Check fprintd, method order and password requirements.";
    };
in
{
  imports = [
    ./admin-password.nix
    ./caelestia.nix
    ./fingerprint.nix
    ./sudo.nix
    ./u2f.nix
  ];

  options.hkk.pam = {
    defaults = methods "u2f" null;
  } // lib.mapAttrs (name: _:
    let
      fallback = if cfg.${name}.primary == cfg.defaults.primary then cfg.defaults.fallback else null;
    in
    (methods cfg.defaults.primary fallback) // {
      password = lib.mkOption {
        type        = lib.types.bool;
        default     = cfg.${name}.primary == "u2f" || !(allowsPasswordless name);
        description = "Require a password before fingerprint authentication. U2F always requires a password.";
      };
    }
  ) services;

  config = lib.mkMerge [
    {
      assertions = lib.mapAttrsToList checkService services;
      security.pam.services = lib.mapAttrs' (name: pamName:
        lib.nameValuePair pamName (mkService name pamName)
      ) services;
    }

    (lib.mkIf (
      (config.services.desktopManager.plasma6.enable || config.programs.hyprland.enable) &&
      config.services.displayManager.sddm.enable &&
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
    })
  ];
}