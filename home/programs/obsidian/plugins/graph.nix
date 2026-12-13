{ lib, ...}:

{
  name   = "graph";
  enable = lib.mkDefault true;

  settings = {
    "collapse-filter"       = lib.mkDefault true;
    search                  = lib.mkDefault "";
    showTags                = lib.mkDefault false;
    showAttachments         = lib.mkDefault false;
    hideUnresolved          = lib.mkDefault true;
    showOrphans             = lib.mkDefault true;

    "collapse-display"      = lib.mkDefault true;
    showArrow               = lib.mkDefault true;
    textFadeMultiplier      = lib.mkDefault 0;
    nodeSizeMultiplier      = lib.mkDefault 1;
    lineSizeMiltiplier      = lib.mkDefault 1;

    "collapse-forces"       = lib.mkDefault true;
    centerStrength          = lib.mkDefault 0.5;
    repelStrength           = lib.mkDefault 10;
    linkStrength            = lib.mkDefault 1;
    linkDistance            = lib.mkDefault 250;

    "collapse-color-groups" = lib.mkDefault true;
    colorGroups = lib.mkDefault [
      {
        query = "tag:#infrastructure";
        color = {
          a   = 1;
          rgb = 7042815;
        };
      }
      {
        query = "tag:#incident";
        color = {
          a   = 1;
          rgb = 16711680;
        };
      }
      {
        query = "tag:#development";
        color = {
          a   = 1;
          rgb = 4769678;
        };
      }
    ];

    scale                   = lib.mkDefault 1;
    close                   = lib.mkDefault true;
  }; 
}
