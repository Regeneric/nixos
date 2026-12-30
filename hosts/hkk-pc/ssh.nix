{ config, lib, ...}:

let
  types = [
    "rsa"
    "ed25519"
    "mldsa44-ed25519"
  ];

  keyName = type:
    "ssh_host_${lib.replaceStrings [ "-" ] [ "_" ] type}_key";
in
{
  sops.secrets = lib.genAttrs (map keyName types) (_: {
    sopsFile = ../../secrets/hkk-pc-ssh-host.yaml;
    owner = "root";
    group = "root";
    mode  = "0400";
    restartUnits = lib.optional (!config.services.openssh.startWhenNeeded) "sshd.service";
  });

  services.openssh = {
    enable           = false;
    generateHostKeys = false;

    hostKeys = map (type: {
      inherit type;
      path = config.sops.secrets.${keyName type}.path;
    }) types;
  };
}
