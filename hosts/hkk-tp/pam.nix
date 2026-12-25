{
  hkk.pam = {
    sudo = {
      primary  = "fingerprint";
      fallback = "u2f";
      password = true;
      timeout  = 30;
    };

    su = {
      primary  = "fingerprint";
      fallback = "u2f";
      password = true;
    };

    polkit = {
      primary  = "fingerprint";
      fallback = "u2f";
      password = true;
    };

    # Login with fingerprint only
    login = {
      primary  = "fingerprint";
      fallback = "u2f";
      password = false;
    };

    # Login with fingerprint only
    kde = {
      primary  = "fingerprint";
      fallback = "u2f";
      password = false;
    };

    # Login with fingerprint only
    caelestia = {
      primary  = "fingerprint";
      fallback = "u2f";
      password = false;
    };
  };
}
