{ pkgs, ... }:

{
  users.groups.hid = {};

  services.udev.packages = [
    (pkgs.writeTextFile {
      name        = "aula-f87-udev-rules";
      destination = "/etc/udev/rules.d/70-aula-f87.rules";

      text = ''
        SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3554", ATTRS{idProduct}=="fa09", IMPORT{builtin}="usb_id", ENV{ID_USB_INTERFACE_NUM}=="01", GROUP="hid", MODE="0660"
      '';
    })
  ];
}
