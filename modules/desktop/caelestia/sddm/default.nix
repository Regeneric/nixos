{ config, lib, pkgs, ... }:

let
  home       = config.home-manager.users.hkk;
  defaults   = home.hkk.caelestia.defaults;
  wallpapers = ../../../../assets/wallpapers;
  wallpaper  = wallpapers + "/${defaults.wallpaper}";
  cli        = lib.getExe home.programs.caelestia.cli.package;
  palette    = import ./colours.nix { inherit pkgs; };

  src = pkgs.fetchFromGitHub {
    owner = "ItsABigIgloo";
    repo  = "caelestia-sddm";
    rev   = "d584aa07e9a8fd8e498015f8142c54335031015c";
    hash  = "sha256-gtOB+NKD8Ixxbqwz/fYhLU68ldnDLiMtyR7Rz2cz9Go=";
  };

  settings = (pkgs.formats.ini { }).generate "theme.conf" {
    General = {
      os   = "NixOS";
      host = config.networking.hostName;
      ap   = false;

      enableWelcomeMessage   = false;
      backgroundVideoEnabled = false;
      sessionPicker          = true;
      AvatarShape            = "hexagon";

      welcomeBgBlur             = true;
      welcomeBgBlurAmount       = "0.7";
      welcomeColorOpacity       = "0.7";
      mainCardBgBlur            = true;
      mainCardBlurAmount        = "0.9";
      mainCardColorOpacity      = "0.9";
      mainCardComponentsOpacity = "1";
    };
  };

  profile = pkgs.writeText "caelestia.json" (builtins.toJSON {
    paths.wallpapersDir = "${wallpapers}";
    wallpapers = home.hkk.caelestia.wallpapers;
  });

  theme = pkgs.stdenvNoCC.mkDerivation {
    name              = "caelestia-sddm-locklike";
    src               = "${src}/themes/locklike";
    patches           = [ ../../../../patches/caelestia/sddm.patch ];
    patchFlags        = [ "-p1" "--fuzz=0" ];
    nativeBuildInputs = [ pkgs.dbus ];
    dontConfigure     = true;
    dontBuild         = true;

    installPhase = ''
      export HOME="$TMPDIR/home" XDG_RUNTIME_DIR="$TMPDIR/runtime"
      export QT_QPA_PLATFORM=offscreen
      state="$HOME/.local/state/caelestia"
      mkdir -p "$HOME/.config/caelestia" "$state/wallpaper"
      mkdir -m700 "$XDG_RUNTIME_DIR"
      cp ${profile} "$HOME/.config/caelestia/config.json"
      printf '%s' ${lib.escapeShellArg "${wallpapers}/${defaults.wallpaper}"} > "$state/wallpaper/path.txt"
      dbus-run-session --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- \
        ${cli} scheme set --name ${lib.escapeShellArg defaults.scheme}

      dest="$out/share/sddm/themes/caelestia"
      mkdir -p "$dest"
      cp -R . "$dest/"
      cd "$dest"
      cp ${wallpaper} assets/background.png
      cp ${../../../../assets/avatars/hkk.webp} assets/avatar.webp
      { printf 'var entries = '; cat config/quotes.json; } > components/Quotes.js
      cat ${settings} > theme.conf
      echo >> theme.conf
      ${palette} < "$state/scheme.json" >> theme.conf
    '';

    postFixup = ''
      ln -s /run/caelestia-sddm/theme.conf.user "$out/share/sddm/themes/caelestia/theme.conf.user"
    '';
  };
in
{
  imports = [ ./sync.nix ];

  config = lib.mkIf (config.services.displayManager.sddm.enable && config.hkk.desktop.environment == "hyprland") {
    fonts.packages = [ pkgs.material-symbols ];
    environment.systemPackages = [ theme ];

    services.displayManager.sddm = {
      theme = lib.mkDefault "caelestia";
      extraPackages = with pkgs.qt6; [
        qt5compat
        qtimageformats
        qtmultimedia
        qtsvg
      ];
    };
  };
}