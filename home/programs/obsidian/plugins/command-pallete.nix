{ lib, ... }:

{
  name   = "command-palette";
  enable = lib.mkDefault true;

  settings = {
    pinned = lib.mkDefault [
      "daily-notes"
      "insert-template"
      "editor:insert-codeblock"
      "editor:insert-callout"
      "editor:insert-table"
      "markdown:add-metadata-property"
      "global-search:open"
      "graph:open-local"
      "file-exporter:reveal-active-file"
      "file-recovery:open"
    ];
  };
}
