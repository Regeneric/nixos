{ config, lib, pkgs, modulesPath, ... }:

{
  imports = [ 
    (modulesPath + "/profiles/qemu-guest.nix")
  ];

  services.qemuGuest.enable      = true;
  services.spice-vdagentd.enable = true;

  boot.initrd.availableKernelModules = [ 
    "ahci" 
    "xhci_pci" 
    "virtio_pci" 
    "sr_mod" 
    "virtio_blk" 
  ];
  
  boot.initrd.kernelModules = [ ];
  boot.kernelModules        = [ "kvm-amd" ];
  boot.extraModulePackages  = [ ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
