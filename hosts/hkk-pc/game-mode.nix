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

  programs.gamemode = {
    enable       = true;
    enableRenice = true;

    settings.general = {
      renice            = 5;
      ioprio            = 0;
      disable_splitlock = 0;
    };
  };
}