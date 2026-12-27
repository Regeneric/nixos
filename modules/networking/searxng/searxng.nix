{ lib, ... }:

{
  services.searx = {
    enable             = lib.mkDefault true;
    domain             = lib.mkDefault "search.itcrowd.net.pl";
    configureNginx     = lib.mkDefault true;
    openFirewall       = lib.mkDefault false;
    redisCreateLocally = lib.mkDefault false;
    environmentFile    = lib.mkDefault "/run/searxng.env";

    # Use the uWSGI socket configured by the NixOS module.
    uwsgiConfig = lib.mkDefault {};

    settings = {
      general = {
        instance_name = lib.mkDefault "SearXNG";
        contact_url   = lib.mkDefault "mailto:abuse@itcrowd.net.pl";
        debug         = lib.mkDefault false;
      };

      server = {
        secret_key      = lib.mkDefault "$SEARX_SECRET_KEY";
        limiter         = lib.mkDefault false;
        public_instance = lib.mkDefault false;
        image_proxy     = lib.mkDefault true;
      };

      search = {
        default_lang = lib.mkDefault "en-US";
        autocomplete = lib.mkDefault "duckduckgo";
      };

      ui.default_locale = lib.mkDefault "en";
    };
  };
}