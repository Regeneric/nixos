{ pkgs, ... }:

{
  userSettings = {
    "window.titleBarStyle"            = "native";
    "window.customTitleBarVisibility" = "never";
    "explorer.compactFolders"         = false;
  };

  extensions = with pkgs.nix-vscode-extensions.vscode-marketplace-release; [
    redhat.vscode-yaml
    openai.chatgpt
  ];
}