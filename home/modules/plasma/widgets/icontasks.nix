{ lib, ... }:

let
  inherit (lib) mkOption types;
  option = type: mkOption { inherit type; };
in
{
  options.hkk.plasma.widgets.icontasks = {
    name = option types.str;

    config.General = {
      launchers                 = option (types.listOf types.str);
      showToolTips              = option types.bool;
      highlightWindows          = option types.bool;
      indicateAudioStreams      = option types.bool;
      fill                      = option types.bool;
      iconSpacing               = option (types.enum [ 0 1 3 ]);
      maxStripes                = option types.ints.positive;
      forceStripes              = option types.bool;
      groupingStrategy          = option (types.enum [ 0 1 ]);
      groupedTaskVisualization  = option (types.enum [ 0 1 2 3 ]);
      sortingStrategy           = option (types.enum [ 0 1 2 3 4 5 ]);
      minimizeActiveTaskOnClick = option types.bool;
      middleClickAction         = option (types.enum [ 0 1 2 3 4 5 ]);
      wheelEnabled              = option (types.enum [ 0 1 2 3 ]);
      wheelSkipMinimized        = option types.bool;
      showOnlyCurrentScreen     = option types.bool;
      showOnlyCurrentDesktop    = option types.bool;
      showOnlyCurrentActivity   = option types.bool;
      showOnlyMinimized         = option types.bool;
      unhideOnAttention         = option types.bool;
      reverseMode               = option types.bool;
    };
  };

  config.hkk.plasma.widgets.icontasks = {
    name = lib.mkDefault "org.kde.plasma.icontasks";

    config.General = {
      launchers                 = lib.mkDefault [];
      showToolTips              = lib.mkDefault true;
      highlightWindows          = lib.mkDefault true;
      indicateAudioStreams      = lib.mkDefault true;
      fill                      = lib.mkDefault false;
      iconSpacing               = lib.mkDefault 1;
      maxStripes                = lib.mkDefault 1;
      forceStripes              = lib.mkDefault false;
      groupingStrategy          = lib.mkDefault 0;
      groupedTaskVisualization  = lib.mkDefault 0;
      sortingStrategy           = lib.mkDefault 1;
      minimizeActiveTaskOnClick = lib.mkDefault true;
      middleClickAction         = lib.mkDefault 2;
      wheelEnabled              = lib.mkDefault 0;
      wheelSkipMinimized        = lib.mkDefault true;
      showOnlyCurrentScreen     = lib.mkDefault true;
      showOnlyCurrentDesktop    = lib.mkDefault true;
      showOnlyCurrentActivity   = lib.mkDefault true;
      showOnlyMinimized         = lib.mkDefault false;
      unhideOnAttention         = lib.mkDefault true;
      reverseMode               = lib.mkDefault false;
    };
  };
}
