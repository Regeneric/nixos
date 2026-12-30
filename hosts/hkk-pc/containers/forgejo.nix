{
  networking.forgejo = {
    enable = true;
    https  = true;
    mount  = "/storage";

    admin = {
      name    = "hkk";
      email   = "hkk@itcrowd.net.pl";
      sshKeys = [ "id_ed25519" ];
    };

    karakeep.enable = true;
  };
}