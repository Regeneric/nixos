web:
{ pkgs, ... }:

{
  imports = [
    ./browser.nix
    ./meilisearch.nix
  ];

  services.karakeep = {
    enable          = true;
    environmentFile = "/run/karakeep.env";

    package = pkgs.karakeep.override {
      pnpm_11_27_0 = pkgs.pnpm_11;
    };

    extraEnvironment = {
      HOSTNAME             = web.address;
      PORT                 = toString web.port;
      NEXTAUTH_URL         = web.baseURL;
      AUTH_TRUSTED_ORIGINS = web.baseURL;

      DISABLE_NEW_RELEASE_CHECK = "true";

      INFERENCE_ENABLE_AUTO_TAGGING       = "false";
      INFERENCE_ENABLE_AUTO_SUMMARIZATION = "false";
      OCR_USE_LLM                         = "false";

      CRAWLER_NUM_WORKERS                   = "1";
      CRAWLER_STORE_SCREENSHOT              = "true";
      CRAWLER_FULL_PAGE_ARCHIVE             = "true";
      CRAWLER_FULL_PAGE_ARCHIVE_MAX_SIZE_MB = "25";
      CRAWLER_VIDEO_DOWNLOAD                = "false";
    };
  };
}