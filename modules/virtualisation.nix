{ config, lib, ... }:

{
  virtualisation.libvirt = {
    enable       = lib.mkDefault false;
    swtpm.enable = lib.mkDefault true;
  };

  virtualisation.libvirtd = {
    qemu.runAsRoot = lib.mkDefault false;
  };

  programs.virt-manager.enable = lib.mkDefault false;
  users.users.hkk.extraGroups  = lib.mkIf config.virtualisation.libvirt.enable (lib.mkDefault [ "libvirtd" ]);
}