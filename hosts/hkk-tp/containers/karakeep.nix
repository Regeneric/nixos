{
  networking.karakeep = {
    enable = true;
    https  = true;

    git = {
      enable = true;     # Enable Git repos archivization
      user   = "hkk";
      mount  = "/storage";

      providers = {
        "github.com"    = "github";       # Use 'github' rules for that source
        "gitlab.com"    = "gitlab";       # Use 'gitlab' rules for that source
        "bitbucket.org" = "bitbucket";    # Use 'bitbucket' rules for that source
        "codeberg.org"  = "forgejo";      # Use 'forgejo' rules for that source
      };
    };

    admin = {
      name  = "hkk";
      email = "hkk@itcrowd.net.pl";
    };
  };
}