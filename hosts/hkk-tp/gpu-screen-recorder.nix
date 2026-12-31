{ pkgs, ... }:

{
  programs.gpu-screen-recorder.enable = true;
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
}
