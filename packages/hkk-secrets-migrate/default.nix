{
  lib,
  writeShellApplication,
  age,
  coreutils,
  diffutils,
  cryptsetup,
  e2fsprogs,
  findutils,
  openssl,
  util-linux,
  systemd,
  pcrlockPolicy,
  pcrlockDirectory,
  pcrs,
  pkiBundle,
}:

writeShellApplication {
  name = "hkk-secrets-migrate";

  runtimeInputs = [
    age
    coreutils
    diffutils
    cryptsetup
    e2fsprogs
    findutils
    openssl
    util-linux
    systemd
  ];

  text = lib.replaceStrings
    [ "@systemd@" "@policy@" "@components@" "@pcrs@" "@keys@" "@measure@" ]
    [
      "${systemd}"
      (lib.escapeShellArg (toString pcrlockPolicy))
      (lib.escapeShellArg (toString pcrlockDirectory))
      (lib.escapeShellArgs (map (pcr: "--pcr=${toString pcr}") pcrs))
      (lib.escapeShellArg "${pkiBundle}/keys")
      "${../hkk-tpm/measure.sh}"
    ]
    (builtins.readFile ./migrate.sh);
}
