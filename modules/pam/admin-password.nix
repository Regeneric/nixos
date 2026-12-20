{ config, lib, pkgs, ... }:

let
  cfg          = config.security.pam.adminPassword;
  pamPwdfile   = pkgs.callPackage ../../packages/pam-pwdfile {};
  pam          = config.security.pam.package;
  passwordFile = config.sops.templates."admin-passwords".path;

  adminRules = name:
    let
      service   = config.security.pam.services.${name};
      unixOrder = service.rules.auth.unix.order;
    in
    {
      rules.auth = {
        admin-user = {
          order      = unixOrder - 2;
          control    = "[success=ignore auth_err=1 default=die]";
          modulePath = "${pam}/lib/security/pam_succeed_if.so";

          args = [
            "quiet"
            "user"
            "in"
            (lib.concatStringsSep ":" cfg.users)
          ];
        };

        admin-password = {
          order      = unixOrder - 1;
          control    = if service.u2f.enable || service.fprintAuth
            then "[success=1 default=die]"
            else "[success=done default=die]";
          modulePath = "${pamPwdfile}/lib/security/pam_pwdfile.so";

          settings = {
            pwdfile = passwordFile;
          };
        };
      };
    };
in
{
  options.security.pam.adminPassword = {
    enable = lib.mkEnableOption "Separate administrative passwords";

    users = lib.mkOption {
      type        = lib.types.listOf lib.types.str;
      default     = [ "hkk" ];
      description = "Users with separate administrative passwords.";
    };

    services = lib.mkOption {
      type = lib.types.listOf lib.types.str;

      default = [
        "sudo"
        "polkit-1"
      ];

      description = "PAM services requiring administrative passwords.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.users != [];
        message   = "Administrative password users cannot be empty.";
      }
      {
        assertion = lib.all
          (user: builtins.hasAttr user config.users.users)
          cfg.users;

        message = "Administrative password user does not exist.";
      }
      {
        assertion = lib.all
          (name: builtins.elem name [ "sudo" "polkit-1" ])
          cfg.services;

        message = "Unsupported administrative PAM service.";
      }
    ] ++ map (name:
      let
        service = config.security.pam.services.${name};
        rules   = service.rules.auth;

        enabledRules = lib.filterAttrs
          (_: rule: rule.enable)
          rules;

        orderedRules = lib.sort
          (a: b: a.order < b.order)
          (lib.attrValues enabledRules);

        ruleNames = map (rule: rule.name) orderedRules;
        policy    = if name == "polkit-1" then config.hkk.pam.polkit else config.hkk.pam.sudo;
        factors =
          lib.optional (service.fprintAuth && policy.primary == "fingerprint") "fprintd"
          ++ lib.optional service.u2f.enable "u2f"
          ++ lib.optional (service.fprintAuth && policy.primary == "u2f") "fprintd";


        expectedRules = [
          "admin-user"
          "admin-password"
          "unix"
        ] ++ factors ++ [
          "deny"
        ];
      in
      {
        assertion =
          ruleNames == expectedRules
          && rules.unix.control ==
            (if factors != [] then "requisite" else "sufficient")
          && (!service.fprintAuth || rules.fprintd.control == "sufficient")
          && (!service.u2f.enable || rules.u2f.control == "sufficient")
          && rules.deny.control == "required";

        message = ''
          Unexpected PAM authentication stack for ${name}.
          Expected: ${lib.concatStringsSep ", " expectedRules}
          Found: ${lib.concatStringsSep ", " ruleNames}
        '';
      }
    ) cfg.services;

    sops.secrets = lib.genAttrs
      (map (user: "${user}-admin-password") cfg.users)
      (_: {
        owner = "root";
        group = "root";
        mode  = "0400";
      });

    sops.templates."admin-passwords" = {
      owner = "root";
      group = "root";
      mode  = "0400";

      content = lib.concatMapStringsSep "\n"
        (user:
          "${user}:${config.sops.placeholder."${user}-admin-password"}"
        )
        cfg.users + "\n";
    };

    security.pam.services = lib.genAttrs cfg.services adminRules;
  };
}
