{ lib, pkgs }:

{ settings ? {}, functions ? [], profiles ? [], custom_sensors ? [], device-settings ? {} }:

let
  # CoolerControl wymaga tabel w jednej linii dla czujników i kanałów.
  field = key: value: "${builtins.toJSON key} = ${encode value}";

  encode = value:
    if builtins.isAttrs value then
      "{ " + lib.concatStringsSep ", " (lib.mapAttrsToList field value) + " }"
    else if builtins.isFloat value then toString value
    else builtins.toJSON value;

  table = title: attrs:
    "${title}\n" + lib.concatStringsSep "\n" (lib.mapAttrsToList field attrs) + "\n";

  sensor = item:
    table "[[custom_sensors]]" (removeAttrs item [ "sources" ])
    + lib.concatMapStrings (table "[[custom_sensors.sources]]") (item.sources or []);

  device = uid: table "[device-settings.${builtins.toJSON uid}]";
in
pkgs.writeText "coolercontrol.toml" (
  table "[settings]" settings
  + lib.concatMapStrings sensor custom_sensors
  + lib.concatMapStrings (table "[[functions]]") functions
  + lib.concatMapStrings (table "[[profiles]]") profiles
  + lib.concatStrings (lib.mapAttrsToList device device-settings)
)