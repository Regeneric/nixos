{ pkgs, ... }:

{
  services.udev.packages = [
    (pkgs.writeTextFile {
      name        = "rpi-pico-udev-rules";
      destination = "/etc/udev/rules.d/70-rpi-pico.rules";

      text = ''
        SUBSYSTEM=="usb"   ,  ATTR{idVendor}=="2e8a",  ATTR{idProduct}=="0003|0009|000a|000c|000f", TAG+="uaccess"
        SUBSYSTEM=="tty"   , ATTRS{idVendor}=="2e8a", ATTRS{idProduct}=="0009|000a|000c"          , TAG+="uaccess"
        SUBSYSTEM=="hidraw", ATTRS{idVendor}=="2e8a", ATTRS{idProduct}=="000c"                    , TAG+="uaccess"
      '';
    })
  ];
}