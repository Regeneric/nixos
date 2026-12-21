{ pkgs, ... }:

{
  programs = {
    steam = {
      extraCompatPackages = let 
        ge = version: suffix: hash:
         let
           toolName = version + suffix;
         in
         pkgs.proton-ge-bin.overrideAttrs {
           inherit version toolName;

           steamDisplayName = "${version} (NixOS)";

           src = pkgs.fetchzip {
             inherit hash;
             url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${version}/${toolName}.tar.gz";
           };
         };
      in [
        # Currnet nixpkgs release
        pkgs.proton-ge-bin

        # Pinned releases
        (ge "GE-Proton10-34" "" "sha256-lzPsYYcrp5NoT3B0WFj3o10Z7tXx7xva1wEP3edeuqM=")
        (ge "GE-Proton9-27"  "" "sha256-70au1dx9co3X+X7xkBCDGf1BxEouuw3zN+7eDyT7i5c=")
      ];
    };
  };
}
