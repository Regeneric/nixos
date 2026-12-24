{
  imports = [
    ../../virtualisation/hkk-vm
  ];

  virtualisation.libvirt.enable = true;
  programs.virt-manager.enable  = true;
}