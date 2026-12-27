{ config, ... }:

{
  # RPi doesn't have RTC battery so we need to access NTP without DNS
  networking.timeServers = [
    "194.146.251.100"    # tempus1.gum.gov.pl    
    "194.146.251.101"    # tempus2.gum.gov.pl
  ];

  services.timesyncd = {
    servers         = config.networking.timeServers;
    fallbackServers = [];
  };
}
