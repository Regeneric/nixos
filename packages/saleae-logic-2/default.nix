{ appimageTools, desktop-file-utils, fetchurl, file }:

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
    desktop="$out/share/applications/${pname}.desktop"
    icon="$out/share/icons/hicolor/512x512/apps/${pname}.png"

    mkdir -p "$out/share/applications"
    substitute ${contents}/Logic.desktop "$desktop" \
      --replace-fail 'Name=Logic' 'Name=Saleae Logic 2' \
      --replace-fail 'Exec=Logic %U' 'Exec=${pname} %U' \
      --replace-fail 'Icon=logic' 'Icon=${pname}'
    install -Dm644 ${contents}/logic.png "$icon"

    ${desktop-file-utils}/bin/desktop-file-validate "$desktop"
    grep -Fxq 'Exec=${pname} %U' "$desktop"
    grep -Fxq 'Icon=${pname}' "$desktop"
    test -x "$out/bin/${pname}"
    test -x ${contents}/usr/lib/logic/Logic.bin
    ${file}/bin/file -b ${contents}/usr/lib/logic/Logic.bin | grep -q 'ARM aarch64'
    ${file}/bin/file -b "$icon" | grep -q 'PNG image data, 512 x 512'
  '';

  extraPkgs = pkgs: with pkgs; [
    libxcrypt-legacy
    alsa-lib
    nss
    gtk3
  ];
}
