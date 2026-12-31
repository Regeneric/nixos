{
  programs.caelestia.privacy.ignore = {
    microphone = [ "discord" "vesktop" "hkk-replay" ];
    camera     = [];
    screen     = [ "hkk-replay" ];
  };

  programs.caelestia.presentation = {
    enable        = true;
    automatic     = true;
    ignore.screen = [ "hkk-replay" ];
  };
}