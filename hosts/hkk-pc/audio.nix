let
  quadCast   = "usb-HP__Inc_HyperX_QuadCast_4111-00";
  cloudAlpha = "usb-HP__Inc_HyperX_Cloud_Alpha_Wireless_00000001-00";

  rename = node: label: {
    matches = [ { "node.name" = node; } ];
    actions.update-props = {
      "node.description" = label;
      "node.nick"        = label;
    };
  };
in
{
  services.pipewire.wireplumber.extraConfig."51-audio-names" = {
    "monitor.alsa.rules" = [
      (rename "alsa_input.${quadCast}.analog-stereo"        "QuadCast - Microphone")
      (rename "alsa_output.${quadCast}.analog-stereo"       "QuadCast - Headphones")
      (rename "alsa_output.${cloudAlpha}.analog-stereo"     "Cloud Alpha - Headphones")
      (rename "alsa_input.${cloudAlpha}.mono-fallback"      "Cloud Alpha - Microphone")
      (rename "alsa_output.pci-0000_09_00.1.hdmi-stereo"    "Acer XV272U - Speakers")
      (rename "alsa_output.pci-0000_0b_00.4.analog-stereo"  "MOBO - Speakers")
      (rename "alsa_input.pci-0000_0b_00.4.analog-stereo"   "MOBO - Microphone")
    ];
  };
}