{ lib, pkgs, ... }:

{
  imports = [
    ./properties.nix
    ./paperless.nix
  ];

  programs.obsidian.defaultSettings = {
    corePlugins = lib.mkDefault [
      (import ./backlink.nix { inherit lib; })
      "bases"
      "bookmarks"
      (import ./canvas.nix { inherit lib; })
      (import ./command-pallete.nix { inherit lib; })
      (import ./daily-notes.nix { inherit lib; })
      "editor-status"
      "file-explorer"
      (import ./file-recovery.nix { inherit lib; })
      "footnotes"
      "global-search"
      (import ./graph.nix { inherit lib; })
      (import ./note-composer.nix { inherit lib; })
      "outgoing-link"    
      "outline"
      (import ./page-preview.nix { inherit lib; })
      "properties"                                  # properties.nix
      "slash-command"
      (import ./switcher.nix { inherit lib; })
      "tag-pane"
      (import ./templates.nix { inherit lib; })
      "word-count"
      "workspaces"
    ];
    
    communityPlugins = lib.mkDefault [
      (import ./dataview.nix { inherit lib pkgs; })
      (import ./templater.nix { inherit lib pkgs; })
    ];
  };
}
