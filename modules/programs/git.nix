{ config, ... }:

{
  sops.secrets.git-identity = {
    sopsFile = ../../secrets/common.yaml;
    owner = config.users.users.hkk.name;
    group = config.users.users.hkk.group;
    mode = "0400";
  };
}
