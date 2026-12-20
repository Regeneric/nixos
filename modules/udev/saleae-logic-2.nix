{ pkgs, ... }:

{
  services.udev.packages = [
    (pkgs.writeTextFile {
      name        = "saleae-logic-rules";
      destination = "/etc/udev/rules.d/70-saleae-logic.rules";

      text = ''
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="0925", ATTR{idProduct}=="3881", TAG+="uaccess"
      '';
    })
  ];
}