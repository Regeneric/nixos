{ pkgs, caelestiaShell }:

let
  midnight = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/refact0r/midnight-discord/5a6b77488bcc7dbf0e7ea0776ea022f53104f738/build/midnight.css";
    hash = "sha256-vLU8wIIPW89UPifldhT3jlTLsta8zZa1Vt0Smm4pqSg=";
  };

  icon = pkgs.fetchurl {
    url = "https://discord.com/assets/7731c77d99babca1a8faec204d98c380.svg";
    hash = "sha256-l+yih5BH/wqZju93Cz8oWE0+rvwYS3au5GSFJDYaiBo=";
  };

  scss = "${caelestiaShell.inputs.caelestia-lib}/src/theme/data/discord.scss";
  logo = "${caelestiaShell}/assets/logo.svg";
in
pkgs.runCommand "caelestia-midnight" {} ''
  mkdir -p "$out"

  sed -n '1,/^\*\//p' ${scss} > "$out/midnight.css"
  sed -e '/^@import url.*fonts.googleapis.com/d' \
      -e '/--dms-icon-svg-url:/d' \
      -e "s|https://discord.com/assets/7731c77d99babca1a8faec204d98c380.svg|data:image/svg+xml;base64,$(base64 -w0 ${icon})|g" \
      ${midnight} >> "$out/midnight.css"

  sed -e '1,/^\*\//d' \
      -e '/^@import url.*midnight.css/d' \
      -e "s|https://raw.githubusercontent.com/caelestia-dots/shell/refs/heads/main/assets/logo.svg|data:image/svg+xml;base64,$(base64 -w0 ${logo})|g" \
      -e 's/JetBrainsMono NF/JetBrainsMono Nerd Font Mono/g' \
      ${scss} > "$out/discord.scss"
''