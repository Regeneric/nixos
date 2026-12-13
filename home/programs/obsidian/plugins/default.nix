{ lib, pkgs, ... }:

{
  imports = [
    ./properties.nix
  ];

  programs.obsidian.defaultSettings = {
    corePlugins = lib.mkDefault [
      "backlink"
      "bases"
      "bookmarks"
      "canvas"
      "command-palette"
      (import ./daily-notes.nix { inherit lib; })   # daily-notes.nix
      "editor-status"
      "file-explorer"
      "file-recovery"
      "footnotes"
      "global-search"
      "graph"
      "note-composer"
      "outgoing-link"    
      "outline"
      "page-preview"
      "properties"                                  # properties.nix
      "slash-command"
      "switcher"
      "tag-pane"
      (import ./templates.nix { inherit lib; })     # templates.nix
      "word-count"
      "workspaces"
    ];
    
    communityPlugins = lib.mkDefault (with pkgs.obsidianPlugins; [
      dataview
      templater-obsidian
    ]);
  };
}
