let
  thinkpad   = "pci-0000_00_1f.3-platform-skl_hda_dsp_generic.HiFi";
  quadCast   = "usb-HP__Inc_HyperX_QuadCast_4111-00";
  cloudAlpha = "usb-HP__Inc_HyperX_Cloud_Alpha_Wireless_00000001-00";

  renameMatching = match: label: {
    matches = [ match ];
    actions.update-props = {
      "node.description" = label;
      "node.nick"        = label;
    };
  };

  rename = node: renameMatching { "node.name" = node; };

  # Match both the Bluetooth profile nodes and the virtual microphone.
  jbl = direction: renameMatching {
    "node.name"        = "~^bluez_${direction}[.].*";
    "node.description" = "JBL Tune 720BT";
  };
in
{
  services.pipewire.wireplumber.extraConfig."51-audio-names" = {
    "monitor.alsa.rules" = [
      (rename "alsa_output.${thinkpad}__Speaker__sink"      "ThinkPad - Speakers")
      (rename "alsa_output.${thinkpad}__Headphones__sink"   "Jack - Headphones")
      (rename "alsa_output.${thinkpad}__HDMI1__sink"        "HDMI / DP 1")
      (rename "alsa_output.${thinkpad}__HDMI2__sink"        "HDMI / DP 2")
      (rename "alsa_output.${thinkpad}__HDMI3__sink"        "HDMI / DP 3")
      (rename "alsa_input.${thinkpad}__Mic1__source"        "ThinkPad - Mic")
      (rename "alsa_input.${thinkpad}__Mic2__source"        "Jack - Mic")

      (rename "alsa_input.${quadCast}.analog-stereo"        "QuadCast - Microphone")
      (rename "alsa_output.${quadCast}.analog-stereo"       "QuadCast - Headphones")
      (rename "alsa_output.${cloudAlpha}.analog-stereo"     "Cloud Alpha - Headphones")
      (rename "alsa_input.${cloudAlpha}.mono-fallback"      "Cloud Alpha - Microphone")
    ];

    "monitor.bluez.rules" = [
      (jbl "output" "JBL Tune 720BT - Headphones")
      (jbl "input"  "JBL Tune 720BT - Microphone")
    ];
  };
}
