{ stdenv, fetchurl, pam, libxcrypt }:

stdenv.mkDerivation {
  pname   = "pam-pwdfile";
  version = "2.0";

  src = fetchurl {
    url  = "https://deb.debian.org/debian/pool/main/libp/libpam-pwdfile/libpam-pwdfile_2.0.orig.tar.gz";
    hash = "sha256-07qOSjHwtQPoKolIvYYhKo/HKmTttAGMR2RSlFzpqV4=";
  };

  buildInputs = [
    pam
    libxcrypt
  ];

  postPatch = ''
    substituteInPlace pam_pwdfile.c \
      --replace-fail \
      'return flags & PAM_DISALLOW_NULL_AUTHTOK ? PAM_AUTH_ERR : PAM_SUCCESS;' \
      'return PAM_AUTH_ERR;'
  '';

  installFlags = [
    "DESTDIR=$(out)"
  ];
}
