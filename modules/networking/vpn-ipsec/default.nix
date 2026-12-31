{ config, lib, pkgs, ... }:

let
  cfg = config.services.strongswan;

  secret = name: key:
    config.sops.placeholder."vpn/${name}/${key}";

  availableProfiles = lib.mapAttrsToList
    (file: _: lib.removeSuffix ".nix" file)
    (lib.filterAttrs
      (file: kind: kind == "regular" && lib.hasSuffix ".nix" file)
      (builtins.readDir ./connections));

  tunnelNames = lib.unique cfg.profiles;

  connections = lib.genAttrs tunnelNames
    (name: import (./connections + "/${name}.nix") { inherit secret; });

  secretNames = [
    "right"
    "rightid"
    "rightsubnet"
    "psk"
    "password"
    "ike"
    "esp"
    "keyexchange"
    "ikelifetime"
    "lifetime"
  ];

  identityKey = name:
    if connections.${name} ? xauth_identity
    then "xauth_identity"
    else "eap_identity";

  secretPaths = lib.concatMap
    (name: map
      (key: "vpn/${name}/${key}")
      (secretNames ++ [ (identityKey name) ])
    )
    tunnelNames;

  renderSections = type: sections:
    lib.concatStringsSep "\n\n" (
      lib.mapAttrsToList (name: values:
        "${type} ${name}\n" +
        lib.generators.toKeyValue {
          mkKeyValue = key: value: "  ${key} = ${value}";
        } values
      ) sections
    );

  mkHelper = name: operation: pkgs.writeShellApplication {
    name = "hkk-ipsec-${name}";

    text = lib.replaceStrings
      [
        "@ipsec@"
        "@operation@"
        "@awk@"
        "@parser@"
        "@config@"
        "@tunnels@"
      ]
      [
        "${pkgs.strongswan}/sbin/ipsec"
        operation
        "${pkgs.gawk}/bin/gawk"
        "${./vpn-ipsec.awk}"
        config.sops.templates."ipsec.conf".path
        (lib.escapeShellArgs tunnelNames)
      ]
      (builtins.readFile ./vpn-ipsec.sh);
  };

  connectHelper    = mkHelper "connect"    "up";
  disconnectHelper = mkHelper "disconnect" "down";
  statusHelper     = mkHelper "status"     "status";

  policy = pkgs.writeTextFile {
    name = "hkk-ipsec-policy";
    destination = "/share/polkit-1/actions/org.hkk.ipsec.policy";

    text = lib.replaceStrings
      [
        "@connect@"
        "@disconnect@"
        "@status@"
      ]
      [
        "${connectHelper}/bin/hkk-ipsec-connect"
        "${disconnectHelper}/bin/hkk-ipsec-disconnect"
        "${statusHelper}/bin/hkk-ipsec-status"
      ]
      (builtins.readFile ./vpn-ipsec.policy);
  };

in
{
  options.services.strongswan.profiles = lib.mkOption {
    type = lib.types.listOf (lib.types.enum availableProfiles);
    default = [];
    description = "IPsec profiles from the connections directory enabled on this host.";
  };

  config = lib.mkMerge [
    {
      services.strongswan.enable = lib.mkDefault (tunnelNames != []);
    }

    (lib.mkIf (cfg.enable && tunnelNames != []) {
      nixpkgs.overlays = [
        (final: prev: {
          strongswan = prev.strongswan.overrideAttrs (old: {
            configureFlags = (old.configureFlags or []) ++ [
              "--enable-ikev1"
            ] ++ lib.optional config.services.resolved.enable "--disable-resolve";
          });
        })
      ];

      assertions = [
        {
          assertion = lib.all
            (name: builtins.match "[a-zA-Z0-9][a-zA-Z0-9_-]*" name != null)
            tunnelNames;

          message = "Invalid IPsec tunnel name.";
        }
      ];

      services.strongswan = {
        inherit connections;

        secrets = [
          config.sops.templates."ipsec.secrets".path
        ];
      };

      sops.secrets = lib.genAttrs secretPaths
        (_: {
          sopsFile = ../../../secrets/common.yaml;
          mode = "0400";
        });

      sops.templates."ipsec.conf" = {
        mode = "0400";
        restartUnits = [ "strongswan.service" ];

        content = lib.concatStringsSep "\n\n" [
          (renderSections "config" { setup = cfg.setup; })
          (renderSections "conn" cfg.connections)
          (renderSections "ca" cfg.ca)
        ];
      };

      sops.templates."ipsec.secrets" = {
        mode = "0400";
        restartUnits = [ "strongswan.service" ];

        content = lib.concatMapStringsSep "\n" (name:
          let
            identity = identityKey name;

            authType =
              if identity == "xauth_identity"
              then "XAUTH"
              else "EAP";
          in
          ''
            %any ${secret name "rightid"} : PSK "${secret name "psk"}"
            ${secret name identity} ${secret name "rightid"} : ${authType} "${secret name "password"}"
          ''
        ) tunnelNames;
      };

      systemd.services.strongswan.serviceConfig.ExecStart =
        lib.mkForce "${pkgs.strongswan}/sbin/ipsec start --nofork --conf ${config.sops.templates."ipsec.conf".path}";

      security.polkit = {
        enable              = lib.mkDefault true;
        enablePkexecWrapper = lib.mkDefault true;
      };

      environment.etc = {
        "strongswan.conf".source =
          config.systemd.services.strongswan.environment.STRONGSWAN_CONF;

        "polkit-1/rules.d/05-hkk-ipsec.rules".source =
          ./vpn-ipsec.rules;
      };

      environment.systemPackages = [
        pkgs.strongswan
        connectHelper
        disconnectHelper
        statusHelper
        policy
      ];
    })
  ];
}
