{ config, lib, pkgs, ... }:

let
  cfg    = config.networking.beszel;
  m      = cfg.monitoring;
  b      = m.batteries;
  v3d    = config.hardware.raspberry-pi.config.all.dt-overlays.vc4-kms-v3d.enable or false;
  csv    = lib.concatStringsSep ",";
  names  = lib.types.listOf (lib.types.strMatching "[^,]+");
  labels = lib.types.attrsOf lib.types.nonEmptyStr;
  option = type: default: lib.mkOption { inherit type default; };
in
{
  options.networking.beszel.monitoring = {
    gpu     = option lib.types.bool true;
    xeIdle  = lib.mkEnableOption "Intel Xe GT activity from idle residency counters";
    wifi    = option lib.types.bool true;
    smart   = option lib.types.bool true;
    journal = option lib.types.bool true;

    batteries = {
      enable      = lib.mkEnableOption "additional battery series in Beszel";
      peripherals = lib.mkEnableOption "hkk-peripherals battery levels";
      bluetooth   = lib.mkEnableOption "BlueZ battery levels";
      upower      = lib.mkEnableOption "UPower peripheral battery levels";
    };

    interfaces       = option (lib.types.nullOr names) null;
    services         = option names [ "*.service" ];
    extraFilesystems = option names [];

    primarySensor = option (lib.types.nullOr lib.types.nonEmptyStr) null;
    temperatures  = option names [ "*" ];
    fans          = option names [ "*" ];

    sensorLabels    = option labels {};
    fanLabels       = option labels {};
    sensorFallbacks = option labels {};
    nvmeKeys        = option labels {};
  };

  config = lib.mkIf cfg.enable {
    # The socket directory needs a static owner even without systemd monitoring.
    users.users.beszel-agent = {
      isSystemUser = true;
      group        = "beszel-agent";
    };

    containers.beszel.config.services.beszel.hub.package =
      lib.mkIf (m.sensorLabels != {} || m.fanLabels != {} || m.sensorFallbacks != {})
        (pkgs.beszel.overrideAttrs (old: {
          webui = old.webui.overrideAttrs (ui: {
            patches = (ui.patches or []) ++ [ ../../patches/beszel/labels.patch ];
            VITE_SENSOR_LABELS = builtins.toJSON {
              inherit (m) sensorLabels fanLabels sensorFallbacks;
            };
          });
        }));

    services.beszel.agent = {
      package = lib.mkIf (m.gpu || b.enable || m.nvmeKeys != {}) (pkgs.beszel.overrideAttrs (old: {
        patches = (old.patches or [])
          ++ lib.optional m.gpu (pkgs.replaceVars ../../patches/beszel/gpu.patch {
            amdIds = "${pkgs.libdrm}/share/libdrm/amdgpu.ids";
            pciIds = "${pkgs.hwdata}/share/hwdata/pci.ids";
          })
          ++ lib.optional (m.gpu && v3d) ../../patches/beszel/v3d.patch
          ++ lib.optional (m.gpu && m.xeIdle) ../../patches/beszel/xe.patch
          ++ lib.optional b.enable ../../patches/beszel/batteries.patch;

        subPackages = [ "internal/cmd/agent" ];
        webui       = null;
        preBuild    = lib.optionalString (m.nvmeKeys != {}) ''
          cd vendor/github.com/shirou/gopsutil/v4/sensors
          chmod u+w . sensors_linux.go
          patch -p1 --fuzz=0 < ${pkgs.replaceVars ../../patches/beszel/nvme.patch {
            keys = lib.concatStringsSep ", " (lib.mapAttrsToList
              (id: key: "${builtins.toJSON id}: ${builtins.toJSON key}") m.nvmeKeys);
          }}
          cd - >/dev/null
        '';
        postInstall = "mv $out/bin/agent $out/bin/beszel-agent";
      }));

      smartmon.enable = m.smart;
      environment = {
        SKIP_GPU          = !m.gpu;
        SKIP_WIFI         = lib.boolToString (!m.wifi);
        SKIP_SYSTEMD      = m.services == [];
        SKIP_SYSTEMD_LOGS = !m.journal || m.services == [];
        SERVICE_PATTERNS  = csv m.services;
        EXTRA_FILESYSTEMS = csv m.extraFilesystems;
        SENSORS           = csv m.temperatures;
        FAN_SENSORS       = csv m.fans;
      }
      // lib.optionalAttrs (m.gpu && m.xeIdle) { GPU_COLLECTOR = [ "intel_sysfs" ]; }
      // lib.optionalAttrs b.enable {
        BATTERY_PERIPHERALS = lib.optionalString b.peripherals "/run/hkk-peripherals/levels.json";
        BATTERY_BLUETOOTH   = lib.boolToString b.bluetooth;
        BATTERY_UPOWER      = lib.boolToString b.upower;
      }
      // lib.optionalAttrs (m.interfaces != null) { NICS = csv m.interfaces; }
      // lib.optionalAttrs (m.primarySensor != null) { PRIMARY_SENSOR = m.primarySensor; }
      // lib.optionalAttrs (!m.smart) { SMART_DEVICES = ""; };
    };
  };
}
