{
  programs.caelestia.gameMode = {
    enable = true;

    # Auto enable Game Mode for Steam games
    steam = {
      enable       = true;
      disableDelay = 3;
      exclude      = [];
    };
  };
}