{ cfg, web }:
{ lib, ... }:

{
  imports = [
    (import ../postgresql.nix "paperless")
  ];

  services.paperless = {
    enable = true;
    inherit (web) address port;

    database.createLocally = true;
    configureTika = cfg.office.enable;

    settings = {
      PAPERLESS_URL          = web.baseURL;
      PAPERLESS_OCR_LANGUAGE = lib.concatStringsSep "+" cfg.ocrLanguages;
      PAPERLESS_AI_ENABLED   = false;
    };
  };
}