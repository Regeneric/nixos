{
  networking.beszel = {
    enable = true;
    https  = true;

    admin.email = "hkk@itcrowd.net.pl";

    monitoring = {
      gpu     = true;
      xeIdle  = true;    # No hwmon energy counter on the integrated Xe GPU.
      wifi    = true;
      smart   = true;
      journal = true;

      batteries = {
        enable      = true;
        peripherals = true;
        bluetooth   = true;
        upower      = true;
      };

      interfaces = [ "enp0s31f6" "wlp0s20f3" "ve-*" ];
      services   = [ "*.service" "*.timer" ];

      primarySensor = "coretemp_package_id_0";
      temperatures = [
        "coretemp_package_id_0"
        "acpitz"
        "spd5118"
        "nvme_*"
        "iwlwifi_*"
      ];

      sensorLabels = {
        coretemp_package_id_0 = "CPU - Package";
        acpitz                = "ACPI - Thermal Zone";
        spd5118               = "RAM - DDR5";
        nvme_composite        = "NVMe - WD SN740 512 GB";
        nvme_sensor_1         = "WD SN740 - Sensor 1";
        nvme_sensor_2         = "WD SN740 - Sensor 2";
        iwlwifi_1             = "Wi-Fi";
      };

      fans = [ "thinkpad_fan1" ];
      fanLabels.thinkpad_fan1 = "ThinkPad - Fan";
    };
  };
}
