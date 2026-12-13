{ lib, ... }:

{
  imports = [
    ./plugins
  ];

  programs.obsidian = {
     defaultSettings = {
       app = {
         vimMode             = lib.mkDefault false;
         spellcheck          = lib.mkDefault true;
         spellcheckLanguages = lib.mkDefault [ "pl" "en-US" ];
         showLineNumber      = lib.mkDefault true;
         readableLineLength  = lib.mkDefault false;
         livePreview         = lib.mkDefault true;
         useMarkdownLinks    = lib.mkDefault false;
         alwaysUpdateLinks   = lib.mkDefault true;
         newLinkFormat       = lib.mkDefault "relative";
       };

       appearance = {
         theme               = lib.mkDefault "system";
         cssTheme            = lib.mkDefault "";
         nativeMenus         = lib.mkDefault true;
         translucency        = lib.mkDefault false;
         baseFontSize        = lib.mkDefault 14;
         accentColor         = lib.mkDefault "";
         interfaceFontFamily = lib.mkDefault "Inter";
         textFontFamily      = lib.mkDefault "Inter";
         monospaceFontFamily = lib.mkDefault "JetBrains Mono";
       };
     };

     vaults = {
       personal = {
         target = "Documents/Obsidian/Personal";
       };

       conpeek = {
         target = "Documents/Obsidian/Conpeek";
       };

       itc = {
         target = "Documents/Obsidian/ITC";
       };
     };
  };
}
