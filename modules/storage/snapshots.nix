
{ config, lib, ... }:

let
  commonConfig = {
    FSTYPE                 = "btrfs";

    QGROUP                 = lib.mkDefault "";
    FREE_LIMIT             = lib.mkDefault "0.2";

    ALLOW_USERS            = lib.mkDefault [];
    ALLOW_GROUPS           = lib.mkDefault [];
    SYNC_ACL               = lib.mkDefault false;

    BACKGROUND_COMPARISON  = lib.mkDefault false;

    NUMBER_CLEANUP         = lib.mkDefault true;
    NUMBER_MIN_AGE         = lib.mkDefault 3600;
    NUMBER_LIMIT           = lib.mkDefault "5-20";
    NUMBER_LIMIT_IMPORTANT = lib.mkDefault 10;

    TIMELINE_CREATE        = lib.mkDefault true;
    TIMELINE_CLEANUP       = lib.mkDefault true;
    TIMELINE_MIN_AGE       = lib.mkDefault 1800;

    EMPTY_PRE_POST_CLEANUP = lib.mkDefault false;
  };
in
{
  services.snapper = {
    snapshotRootOnBoot = lib.mkDefault false;
    snapshotInterval   = lib.mkDefault "hourly";
    cleanupInterval    = lib.mkDefault "1d";
    persistentTimer    = lib.mkDefault true;

    configs = {
      root = commonConfig // {
        SUBVOLUME = "/";

        TIMELINE_LIMIT_HOURLY    = lib.mkDefault "2-5";
        TIMELINE_LIMIT_DAILY     = lib.mkDefault "3-7";
        TIMELINE_LIMIT_WEEKLY    = lib.mkDefault 0;
        TIMELINE_LIMIT_MONTHLY   = lib.mkDefault 0;
        TIMELINE_LIMIT_QUARTERLY = lib.mkDefault 0;
        TIMELINE_LIMIT_YEARLY    = lib.mkDefault 0;
      };

      home = commonConfig // {
        SUBVOLUME = "/home";

        TIMELINE_LIMIT_HOURLY    = lib.mkDefault "5-10";
        TIMELINE_LIMIT_DAILY     = lib.mkDefault "3-7";
        TIMELINE_LIMIT_WEEKLY    = lib.mkDefault "2-4";
        TIMELINE_LIMIT_MONTHLY   = lib.mkDefault "1-3";
        TIMELINE_LIMIT_QUARTERLY = lib.mkDefault 0;
        TIMELINE_LIMIT_YEARLY    = lib.mkDefault 0;
      };

      containers = lib.mkIf (config.fileSystems ? "/var/lib/nixos-containers") (commonConfig // {
        SUBVOLUME = "/var/lib/nixos-containers";

        TIMELINE_LIMIT_HOURLY    = lib.mkDefault 3;
        TIMELINE_LIMIT_DAILY     = lib.mkDefault 3;
        TIMELINE_LIMIT_WEEKLY    = lib.mkDefault 2;
        TIMELINE_LIMIT_MONTHLY   = lib.mkDefault 0;
        TIMELINE_LIMIT_QUARTERLY = lib.mkDefault 0;
        TIMELINE_LIMIT_YEARLY    = lib.mkDefault 0;
      });
    };
  };
}
