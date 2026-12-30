{ lib, pkgs, ... }:

let
  generate = import ../../modules/programs/coolercontrol/generate.nix { inherit lib pkgs; };

  # k10temp, Tctl
  cpu = {
    device_uid = "4d5e7310aff29774aff03cb9fc7f9d87ebee8941a723ea491bd4a2da654d95d1";
    temp_name  = "temp1";
  };

  average = {
    device_uid = "19e098e312e1b1b39163a343ea22b6ea17f18ec1a803ffe0ce44f5bacd6076ee";
    temp_name  = "CPU SMA";
  };

  board = "00a4da18625f56275c89e2fcd25a83c08c5ad3326452fa7e252fcc8a89c92493";
  fans  = [ "fan2" "fan5" "fan7" ];
  pump  = "fan1";

  standard = {
    f_type                 = "Standard";
    deviance               = 0.0;
    response_delay         = 0;
    only_downward          = false;
    threshold_hopping      = false;
    bypass_min_at_extremes = true;
  };
in
{
  assertions = [{
    assertion = pump == null || !(builtins.elem pump fans);
    message   = "CoolerControl: pump and fan channels must be distinct.";
  }];

  programs.coolercontrol.configFile = generate {
    settings = {
      apply_on_boot = true;
      poll_rate     = 1.0;
    };

    custom_sensors = [{
      id                  = average.temp_name;
      cs_type             = "TimeAverage";
      time_window_seconds = 5;
      sources             = [{ temp_source = cpu; weight = 1; }];
    }];

    functions = [
      (standard // {
        uid                       = "smooth";
        name                      = "CPU Smooth";
        duty_minimum              = 2;
        duty_maximum              = 10;
        step_size_min_decreasing  = 2;
        step_size_max_decreasing  = 3;
        stabilization_window_up   = 0;
        stabilization_window_down = 5;
      })
      (standard // {
        uid                      = "guard";
        name                     = "CPU Guard";
        duty_minimum             = 1;
        duty_maximum             = 100;
        step_size_min_decreasing = 1;
        step_size_max_decreasing = 3;
        stabilization_window_up  = 2;
      })
    ];

    profiles = [
      {
        uid           = "cpu-curve";
        name          = "CPU Curve";
        p_type        = "Graph";
        function_uid  = "smooth";
        temp_source   = average;
        speed_profile = [
          [ 30 30 ] [ 40 35 ] [ 50 40 ] [ 55 40 ] [ 60 45 ]
          [ 65 50 ] [ 70 65 ] [ 75 80 ] [ 80 100 ] [ 90 100 ]
        ];
      }
      {
        uid           = "cpu-guard";
        name          = "CPU Guard";
        p_type        = "Graph";
        function_uid  = "guard";
        temp_source   = cpu;
        speed_profile = [ [ 30 30 ] [ 84.999 30 ] [ 85 100 ] [ 90 100 ] ];
      }
      {
        uid                 = "cpu";
        name                = "CPU";
        p_type              = "Mix";
        mix_function_type   = "Max";
        member_profile_uids = [ "cpu-curve" "cpu-guard" ];
      }
    ];

    device-settings = lib.optionalAttrs (fans != [] || pump != null) {
      ${board} = lib.genAttrs fans (_: { profile_uid = "cpu"; })
        // lib.optionalAttrs (pump != null) {
          ${pump}.speed_fixed = 80;
        };
    };
  };
}