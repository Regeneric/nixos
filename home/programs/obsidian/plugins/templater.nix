{ lib, pkgs, ... }:

{
  pkg    = pkgs.obsidianPlugins.templater-obsidian;
  enable = lib.mkDefault true;

  settings = {
    data_version                    = lib.mkDefault 2;

    templates_folder                = lib.mkDefault "Templates";
    trigger_on_file_creation_mode   = lib.mkDefault "none";
    only_trigger_for_matching_files = lib.mkDefault false;
    folder_templates                = lib.mkDefault [];
    file_templates                  = lib.mkDefault [];
    ignore_folders_on_creation      = lib.mkDefault [];
    startup_templates               = lib.mkDefault [];
    enabled_templates_hotkeys       = lib.mkDefault [];

    auto_jump_to_cursor             = lib.mkDefault true;
    jump_to_cursor_after_file_name  = lib.mkDefault false;
    syntax_highlighting             = lib.mkDefault true;
    syntax_highlighting_mobile      = lib.mkDefault false;
    intellisense_render             = lib.mkDefault "1";

    user_scripts_folder             = lib.mkDefault "";
    command_timeout                 = lib.mkDefault 5;
    shell_path                      = lib.mkDefault "";
    templates_pairs                 = lib.mkDefault [];
  };
}
