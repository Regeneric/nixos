{ pkgs, ... }:

{
  users.groups.hid = {};

  services.udev.packages = [
    (pkgs.writeTextFile {
      name        = "hyperx-cloud-alpha-wireless-udev-rules";
      destination = "/etc/udev/rules.d/70-hyperx-cloud-alpha-wireless.rules";

      text = ''
        SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03f0", ATTRS{idProduct}=="098d", IMPORT{builtin}="usb_id", ENV{ID_USB_INTERFACE_NUM}=="03", GROUP="hid", MODE="0660"
      '';
    })
  ];
}
