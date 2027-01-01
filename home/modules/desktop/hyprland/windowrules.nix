{ config, lib, ... }:

let
  hypr = config.wayland.windowManager.hyprland;

  dialog = match: {
    inherit match;
    float  = true;
    center = true;
    size   = "(monitor_w*0.60) (monitor_h*0.70)";
  };

  popup = match: {
    match = match // { xwayland = true; };
    no_dim    = true;
    no_shadow = true;
    no_blur   = true;
    opaque    = true;
    rounding  = 10;
  };
in
{
  wayland.windowManager.hyprland.settings.window_rule = lib.mkIf hypr.enable [
    {
      match = {
        float    = true;
        xwayland = false;
        class    = "negative:^hkk-dropdown$";
      };
      center = true;
    }
    {
      match.title = "Picture(-| )in(-| )[Pp]icture|Obraz w obrazie";
      float = true;
      pin = true;
      keep_aspect_ratio = true;
      move = "(monitor_w*0.98-window_w) (monitor_h*0.97-window_h)";
    }

    (dialog { title = "(Select|Open)( a)? (File|Folder)s?|Save As|Blender File View"; })
    (dialog { title = "(Wybierz|Otwórz) (plik|pliki|folder|foldery|katalog)|Zapisz jako"; })
    (dialog { class = "gimp"; title = "(Save|Export) Image"; })
    (dialog { class = "com[.]saivert[.]pwvucontrol|org[.]pulseaudio[.]pavucontrol"; })

    {
      match.class = "[Bb]itwarden|(brave|chrome)-nngceckbapebfimnlniiiahkandclblb-.*";
      float  = true;
      center = true;
      size   = "(monitor_w*0.20) (monitor_h*0.54)";
    }
    {
      match = { class = "steam"; title = "Friends List|Lista znajomych"; };
      float = true;
    }
    {
      match.class = "yad|zenity|blueman-manager|swappy";
      float = true;
      center = true;
    }
    {
      match.title = ''File (Operation|Upload)( Progress)?|.* Properties|Rename ".*"'';
      float = true;
      center = true;
    }

    (popup { title = "win[0-9]+"; })
    (popup { class = "steam"; title = "^$"; })
    (popup { class = "^$"; title = "^$"; initial_class = "^$"; initial_title = "^$"; })

    {
      match.class  = "steam_app_([0-9]+|default)|gamescope";
      tag          = "+game";
      opaque       = true;
      idle_inhibit = "always";
    }
  ];
}