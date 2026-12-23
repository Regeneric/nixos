{ lib, ... }:

let
  inherit (lib) mkOption types;
  option = type: mkOption { inherit type; };
in
{
  options.hkk.plasma.widgets.kickoff = {
    name = option types.str;

    config = {
      popupWidth = option types.ints.positive;
      popupHeight = option types.ints.positive;

      General = {
        icon = option types.str;
        menuLabel = option types.str;

        alphaSort = option types.bool;
        compactMode = option types.bool;
        paneSwap = option types.bool;

        favoritesDisplay = option (types.enum [ 0 1 ]);
        applicationsDisplay = option (types.enum [ 0 1 ]);

        primaryActions = option (types.enum [ 0 1 2 3 ]);
        systemFavorites = option types.str;
        showActionButtonCaptions = option types.bool;

        pin = option types.bool;
        switchCategoryOnHover = option types.bool;
      };
    };
  };

  config.hkk.plasma.widgets.kickoff = {
    name = lib.mkDefault "org.kde.plasma.kickoff";

    config = {
      popupWidth = lib.mkDefault 650;
      popupHeight = lib.mkDefault 500;

      General = {
        icon = lib.mkDefault "nix-snowflake-white";
        menuLabel = lib.mkDefault "";

        alphaSort = lib.mkDefault true;
        compactMode = lib.mkDefault true;
        paneSwap = lib.mkDefault false;

        favoritesDisplay = lib.mkDefault 1;
        applicationsDisplay = lib.mkDefault 1;

        primaryActions = lib.mkDefault 3;
        systemFavorites = lib.mkDefault (builtins.concatStringsSep ''\\,'' [
          "lock-screen"
          "logout"
          "save-session"
          "switch-user"
          "suspend"
          "hibernate"
          "reboot"
          "shutdown"
        ]);

        showActionButtonCaptions = lib.mkDefault false;

        pin = lib.mkDefault false;
        switchCategoryOnHover = lib.mkDefault false;
      };
    };
  };
}
