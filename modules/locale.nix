{ lib, ... }:

{
  time.timeZone = lib.mkDefault "Europe/Warsaw";

  i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS             = lib.mkDefault "pl_PL.UTF-8";
    LC_IDENTIFICATION      = lib.mkDefault "pl_PL.UTF-8";
    LC_MEASUREMENT         = lib.mkDefault "pl_PL.UTF-8";
    LC_MONETARY            = lib.mkDefault "pl_PL.UTF-8";
    LC_NAME                = lib.mkDefault "pl_PL.UTF-8";
    LC_NUMERIC             = lib.mkDefault "pl_PL.UTF-8";
    LC_PAPER               = lib.mkDefault "pl_PL.UTF-8";
    LC_TELEPHONE           = lib.mkDefault "pl_PL.UTF-8";
    LC_TIME                = lib.mkDefault "en_GB.UTF-8";
  };

  services.xserver.xkb = {
    layout  = lib.mkDefault "pl";
    variant = lib.mkDefault "";
  };
  console.keyMap = lib.mkDefault "pl2";
}
