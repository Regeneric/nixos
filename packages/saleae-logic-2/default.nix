{ appimageTools, fetchurl }:

let
  pname   = "saleae-logic-2";
  version = "2.4.51";

  src = fetchurl {
    url  = "https://downloads2.saleae.com/logic2/Logic-${version}-linux-arm64.AppImage";
    hash = "sha256-TGIMSUAiqlb7oTB6idIVqgLjUBsqcf9qCM8UKkHQDOs=";
  };

  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    mkdir -p "$out/share/applications"
    substitute ${contents}/Logic.desktop "$out/share/applications/${pname}.desktop" \
      --replace-fail 'Name=Logic' 'Name=Saleae Logic 2' \
      --replace-fail 'Exec=Logic %U' 'Exec=${pname} %U' \
      --replace-fail 'Icon=logic' 'Icon=${pname}'
    install -Dm644 ${contents}/logic.png \ 
      "$out/share/icons/hicolor/512x512/apps/${pname}.png"
  '';

  extraPkgs = pkgs: with pkgs; [
    libxcrypt-legacy
    alsa-lib
    nss
    gtk3
  ];
}
