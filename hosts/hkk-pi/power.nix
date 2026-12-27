{
  services.tuned = {
    enable     = true;
    ppdSupport = true;

    ppdSettings = {
      main = {
        default           = "performance";
        battery_detection = false;
      };

      profiles = {
        power-saver = "pi-powersave";
        balanced    = "pi-balanced";
        performance = "pi-performance";
      };
    };

    profiles = {
      pi-powersave.cpu.governor   = "powersave";    # 1.5 GHz
      pi-balanced.cpu.governor    = "schedutil";    # 1.5 - 2.4 GHz
      pi-performance.cpu.governor = "performance";  # 2.4 GHz
    };
  };
}