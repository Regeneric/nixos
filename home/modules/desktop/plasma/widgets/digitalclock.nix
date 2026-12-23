{ lib, ... }:

let
  inherit (lib) mkDefault mkOption types;
  option = type: mkOption { inherit type; };
in
{
  options.hkk.plasma.widgets.digitalclock = {
    name = option types.str;

    # https://invent.kde.org/plasma/plasma-workspace/-/blob/master/applets/digital-clock/main.xml
    config.Appearance = {
      showLocalTimezone      = option types.bool;
      showSeconds            = option (types.enum [ 0 1 2 ]);
      showDate               = option types.bool;
      dateFormat             = option (types.enum [ "shortDate" "longDate" "isoDate" "custom" ]);
      customDateFormat       = option types.str;
      autoFontAndSize        = option types.bool;
      fontFamily             = option types.str;
      boldText               = option types.bool;
      italicText             = option types.bool;
      fontWeight             = option types.ints.positive;
      fontStyleName          = option types.str;
      fontSize               = option types.ints.positive;
      timeFormat             = option types.str;
      selectedTimeZones      = option (types.listOf types.str);
      lastSelectedTimezone   = option types.str;
      wheelChangesTimezone   = option types.bool;
      displayTimezoneFormat  = option (types.enum [ 0 1 2 ]);
      showWeekNumbers        = option types.bool;
      use24hFormat           = option types.ints.positive;
      firstDayOfWeek         = option (types.ints.between (-1) 6);
      enabledCalendarPlugins = option (types.listOf types.str);
      pin                    = option types.bool;
      dateDisplayFormat      = option (types.enum [ 0 1 2 ]);
    };
  };

  config.hkk.plasma.widgets.digitalclock = {
    name = lib.mkDefault "org.kde.plasma.digitalclock";

    config.Appearance = {
      showLocalTimezone      = mkDefault false;
      showSeconds            = mkDefault 0;
      showDate               = mkDefault true;
      dateFormat             = mkDefault "custom";
      customDateFormat       = mkDefault "dd.MM.yyyy";
      autoFontAndSize        = mkDefault true;
      fontFamily             = mkDefault "";
      boldText               = mkDefault false;
      italicText             = mkDefault false;
      fontWeight             = mkDefault 50;
      fontStyleName          = mkDefault "";
      fontSize               = mkDefault 10;
      timeFormat             = mkDefault "default";    # Plasma ignores it, lol  -  https://github.com/KDE/plasma-workspace/-/blob/master/applets/digital-clock/DigitalClock.qml
      selectedTimeZones      = mkDefault [ "Local" ];
      lastSelectedTimezone   = mkDefault "Local";
      wheelChangesTimezone   = mkDefault false;
      displayTimezoneFormat  = mkDefault 0;
      showWeekNumbers        = mkDefault true;
      use24hFormat           = mkDefault 2;
      firstDayOfWeek         = mkDefault 1;
      enabledCalendarPlugins = mkDefault [];
      pin                    = mkDefault false;
      dateDisplayFormat      = mkDefault 2;
    };
  };
}
