{ lib, ... }:

{
  mangoHud = {
    enable = lib.mkDefault true;

    settings = {
      position            = lib.mkDefault "top-left";
      font_size           = lib.mkDefault 12;
      background_alpha    = lib.mkDefault "0.45";
      round_corners       = lib.mkDefault 8;
      toggle_hud          = lib.mkDefault "Shift_R+F12";
      no_display          = lib.mkDefault false;

      fps                 = lib.mkDefault true;
      frametime           = lib.mkDefault true;
      frame_timing        = lib.mkDefault false;
      fps_limit           = lib.mkDefault 170;
      show_fps_limit      = lib.mkDefault false;

      gpu_stats           = lib.mkDefault true;
      gpu_temp            = lib.mkDefault true;
      gpu_power           = lib.mkDefault false;
      gpu_core_clock      = lib.mkDefault false;
      gpu_mem_clock       = lib.mkDefault false;
      gpu_fan             = lib.mkDefault false;
      vram                = lib.mkDefault true;
      gpu_junction_temp   = lib.mkDefault false;
      gpu_mem_temp        = lib.mkDefault false;
      gpu_voltage         = lib.mkDefault false;

      cpu_stats           = lib.mkDefault true;
      cpu_temp            = lib.mkDefault true;
      cpu_power           = lib.mkDefault true;
      cpu_mhz             = lib.mkDefault true;
      ram                 = lib.mkDefault true;
      swap                = lib.mkDefault true;

      wine                = lib.mkDefault false;
      engine_version      = lib.mkDefault false;
      resolution          = lib.mkDefault false;
      refresh_rate        = lib.mkDefault true;
      display_server      = lib.mkDefault false;
      gamemode            = lib.mkDefault true;

      device_battery      = lib.mkDefault "";       # gamepad,mouse
      device_battery_icon = lib.mkDefault false;
    };
  };
}