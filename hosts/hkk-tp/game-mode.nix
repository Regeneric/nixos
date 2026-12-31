{
  services.hkk-game-mode = {
    enable       = true;
    user         = "hkk";
    powerProfile = "performance";

    containers = {
      enable  = true;                     # Stop all running containers
      exclude = [ "pihole" "beszel" ];    # Do not stop these containers
    };
  };
}
