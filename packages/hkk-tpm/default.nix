{ lib
, writeShellApplication
, symlinkJoin
, systemd
, coreutils
, cryptsetup
, jq
, util-linux
, sbsigntool
, openssl
, findutils
, pcrs
, pcrlockDirectory
, pcrlockPolicy
, pkiBundle ? "/nix/var/secrets/secureboot"
, requireAge
, esp ? "/boot"
}:

let
  pcrArgs = values:
    lib.escapeShellArgs (
      map (pcr: "--pcr=${toString pcr}") values
    );

  mkScript = name: writeShellApplication {
    inherit name;

    runtimeInputs = [
      coreutils
      systemd
      cryptsetup
      jq
      util-linux
      sbsigntool
      openssl
      findutils
    ];

    text = lib.replaceStrings
      [
        "@pcrlock@"
        "@policy@"
        "@policyArgs@"
        "@pcrArgs@"
        "@preparePcrArgs@"
        "@crypt@"
        "@keys@"
        "@esp@"
        "@components@"
        "@age@"
      ]
      [
        "${systemd}/lib/systemd/systemd-pcrlock"

        (lib.escapeShellArg (toString pcrlockPolicy))

        (lib.escapeShellArgs [
          "--components=/etc/pcrlock.d"
          "--components=${pcrlockDirectory}"
          "--policy=${pcrlockPolicy}"
          "--location=770"
          "--strict=yes"
        ])

        (pcrArgs pcrs)

        (pcrArgs (lib.remove 1 pcrs))

        "${systemd}/bin/systemd-cryptsetup"

        (lib.escapeShellArg "${pkiBundle}/keys")

        (lib.escapeShellArg esp)

        (lib.escapeShellArg (toString pcrlockDirectory))

        (if requireAge then "1" else "0")
      ]
      (builtins.readFile (./. + "/${name}.sh"));
  };
in
symlinkJoin {
  name = "hkk-tpm";

  paths = [
    (mkScript "hkk-tpm-prepare")
    (mkScript "hkk-tpm-recover")
  ];
}
