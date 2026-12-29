{ config, lib, ... }:

{
  config = lib.mkIf config.programs.gpu-screen-recorder.enable {
    users.groups.replay.members = [ "hkk" ];

    security.wrappers.gsr-kms-server = {
      group       = lib.mkForce "replay";
      permissions = "u+rx,g+rx,o-rwx";
    };
  };
}