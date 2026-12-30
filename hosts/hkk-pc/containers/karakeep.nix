{
  networking.karakeep = {
    enable = true;
    https  = true;

    github = {
      enable = true;
      user   = "hkk";
      mount  = "/storage";
    };

    admin = {
      name  = "hkk";
      email = "hkk@itcrowd.net.pl";
    };
  };
}