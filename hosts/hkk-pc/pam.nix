{
  hkk.pam = {
    sudo = {
      primary  = "u2f";
      fallback = null;
      password = true;
      timeout  = 30;
    };
    
    su = {
      primary  = "u2f";
      fallback = null;
      password = true;
    };

    polkit = {
      primary  = "u2f";
      fallback = null;
      password = true;
    };

    login = {
      primary  = "u2f";
      fallback = null;
      password = true;
    };

    kde = {
      primary  = "u2f";
      fallback = null;
      password = true;
    };
  };
}
