{ config, lib, ... }:

let
  users = [
    config.users.users.hkk
    config.users.users.root
  ];

  keys = [
    "ansible"
    "conpeek-worker"
    "cpk"
    "id_ed25519"
  ];

  pubKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILx3m1dW36msMvoQq0cLyzP7CRoTjiZb1t8M+lCMsRaJ hkk-pc"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEeagrIkI3hAufhoPEGVZkLtIQCpDx6zrKNO6no1iK5C hbatkiewicz"
  ];

  files = keys ++ map (key: "${key}.pub") keys;

  secretName = user: file: "ssh-${user.name}-${file}";

  userSecrets = user:
    lib.listToAttrs (
      map (file: {
        name = secretName user file;

        value = {
          key = "ssh-${file}";
          sopsFile = ../../secrets/common.yaml;
          owner = user.name;
          group = user.group;
          mode = if lib.hasSuffix ".pub" file then "0644" else "0400";
          path = "${user.home}/.ssh/${file}";
        };
      }) files
    ) // {
      ${secretName user "config"} = {
        sopsFile = ../../secrets/ssh-config.enc;
        format = "binary";
        owner = user.name;
        group = user.group;
        mode = "0400";
        path = "${user.home}/.ssh/config";
      };
    };
in
{
  users.users = {
    hkk.openssh.authorizedKeys = {
      keys = lib.mkDefault pubKeys;
    };
  };

  systemd.tmpfiles.rules = map (user:
    "d ${user.home}/.ssh 0700 ${user.name} ${user.group} -"
  ) users;

  sops.secrets = lib.mkMerge (map userSecrets users);
}
