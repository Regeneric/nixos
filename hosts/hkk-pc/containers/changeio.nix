{
  networking.changeio = {
    enable = true;
    https  = true;

    browser = {
      enable      = true;
      onDemand    = true;
      idleTimeout = "5min";
    };

    miniflux.enable = true;

    watches = {
      Hardware = {
        "x-kom - G.SKILL Ripjaws V 32 GB (DDR4)" = {
          url      = "https://www.skapiec.pl/site/cat/7/comp/15216340";
          interval = "6h";
          browser  = true;
          selector = ".product-offer:has(img[alt='x-kom.pl']) .product-offer__pricing-and-cta__price";
        };
      };

      Shopping = {};

      Documentation = {
        "Raspberry Pi Pico - C/C++ SDK" = {
          url      = "https://api.github.com/repos/raspberrypi/pico-sdk/releases/latest";
          interval = "12h";
          selector = "json:$.tag_name";
        };
      };

      Firmware = {
        "Raspberry Pi 500+ - EEPROM" = {
          url      = "https://raw.githubusercontent.com/raspberrypi/rpi-eeprom/master/firmware-2712/release-notes.md";
          interval = "24h";
        };
      };
    };
  };
}