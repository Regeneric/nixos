{
  networking.beszel = {
    enable = true;
    https  = true;

    admin.email = "hkk@itcrowd.net.pl";

    monitoring = {
      gpu     = true;
      wifi    = true;
      smart   = true;
      journal = true;

      batteries = {
        enable      = true;
        peripherals = true;
        bluetooth   = true;
        upower      = true;
      };

      interfaces = [ "enp6s0" "wlp5s0" "ve-*" ];
      services   = [ "*.service" "*.timer" ];

      extraFilesystems = [
        "/storage__Storage"
        "/var/log__Work"
      ];

      primarySensor = "k10temp_tctl";
      temperatures = [
        "k10temp_*"
        "amdgpu_*"
        "nvme_*"
        "nct6798_systin"
        "iwlwifi_*"
      ];

      nvmeKeys = {
        "INTEL SSDPEKKW128G7/composite" = "nvme_composite";
        "CT500P5PSSD8/composite"        = "nvme_composite_1";
        "CT500P5PSSD8/sensor_1"         = "nvme_sensor_1";
      };

      sensorLabels = {
        k10temp_tctl     = "CPU - Tctl";
        k10temp_tccd1    = "CPU - CCD 1";
        amdgpu_mem       = "GPU - VRAM";
        amdgpu_junction  = "GPU - Hotspot";
        amdgpu_edge      = "GPU - Edge";
        nct6798_systin   = "Motherboard";
        iwlwifi_1        = "Wi-Fi";
        nvme_composite   = "NVMe - Intel 128 GB";
        nvme_composite_1 = "NVMe - Crucial 500 GB";
        nvme_sensor_1    = "Crucial 500 GB - Sensor 1";
      };

      sensorFallbacks.amdgpu_edge = "AMD Radeon RX 9070 XT";

      fans = [
        "nct6798_fan2"
        "nct6798_fan5"
        "nct6798_fan7"
        "amdgpu_fan1"
      ];

      fanLabels = {
        nct6798_fan2 = "Radiator - Front";
        nct6798_fan5 = "Case - Top";
        nct6798_fan7 = "Case - Rear";
        amdgpu_fan1  = "GPU - Fans";
      };
    };
  };
}