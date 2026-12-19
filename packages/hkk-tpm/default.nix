{ lib
, writeShellApplication
, writeText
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
, containers
, esp ? "/boot"
}:

let
  # Include only public configuration, never the contents of the images.
  plan = writeText "hkk-tpm-containers.json" (builtins.toJSON (
    lib.mapAttrsToList (name: container: {
      inherit name;
      inherit (container) image mountpoint optional onDemand;
    }) containers
  ));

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
        "@plan@"
        "@measure@"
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

        (lib.escapeShellArg (toString plan))
        "${./measure.sh}"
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
