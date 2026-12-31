{
  networking.paperless = {
    enable = true;
    https  = true;
    mount  = "/storage";
    user   = "hkk";

    admin = {
      name  = "hkk";
      email = "hkk@itcrowd.net.pl";
    };

    ocrLanguages    = [ "pol" "eng" ];
    office.enable   = true;

    obsidian = {
      enable = true;
      tags = {
        conpeek = "conpeek";    # vault = "tag";
        itc     = "itc";        # foo = "bar";
      };
    };

    ai = {
      enable     = true;
      automatic  = false;
      triggerTag = "ai-analyze";
      model      = "gpt-6.3-astra";
    };
  };
}