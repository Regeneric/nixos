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
    obsidian.enable = true;
  };
}