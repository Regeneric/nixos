{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = config.hkk.caelestia.theme.targets.spicetify;
  spotify = pkgs.spotify;

  available = lib.meta.availableOn pkgs.stdenv.hostPlatform spotify
    && !(builtins.elem spotify config.home.excludePackages);

  css = pkgs.fetchurl {
    url  = "https://raw.githubusercontent.com/caelestia-dots/caelestia/2d55cc3a845788682404f81c5cc1faeec97a553b/spicetify/Themes/caelestia/user.css";
    hash = "sha256-qfIz6aPQf+W+kMhnWVe67q7JkQPM/kTNw1eLH2XdxJo=";
  };

  cache = "${config.xdg.cacheHome}/caelestia/spotify";

  prepare = pkgs.writeShellScript "prepare-spotify" ''
    set -euo pipefail

    cache=${lib.escapeShellArg cache}
    palette=${lib.escapeShellArg "${config.xdg.configHome}/spicetify/Themes/caelestia/color.ini"}

    if [[ ! -s "$palette" ]]; then
      name=$(${lib.getExe cfg.cli.package} scheme get --name)
      ${lib.getExe cfg.cli.package} scheme set --name "$name"
    fi

    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.util-linux pkgs.spicetify-cli ]}
    apps=${spotify}/share/spotify/Apps
    version=${lib.escapeShellArg spotify.version}
    css=${css}

    ${builtins.readFile ./prepare.sh}
  '';

  launcher = pkgs.writeShellScript "spotify" ''
    if ${prepare}; then
      exec ${lib.getExe spotify} --app-directory=${lib.escapeShellArg cache}/Apps "$@"
    fi

    echo "Failed to apply Caelestia theme. Starting stock Spotify." >&2
    exec ${lib.getExe spotify} "$@"
  '';

  themed = pkgs.symlinkJoin {
    name  = "${spotify.name}-caelestia";
    paths = [ spotify ];
    meta  = removeAttrs spotify.meta [ "outputsToInstall" ];

    postBuild = ''
      ln -sfn ${launcher} "$out/bin/spotify"
    '';
  };
in
{
  config = lib.mkIf (cfg.enable && cfg.cli.enable && available) {
    hkk.caelestia.theme.targets.spicetify = lib.mkDefault true;

    home.packageTransforms = lib.mkIf enabled [
      (package: if package == spotify then themed else package)
    ];
  };
}