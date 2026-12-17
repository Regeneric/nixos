{
  lib,
  writeShellApplication,
  writeText,
  coreutils,
  cryptsetup,
  e2fsprogs,
  util-linux,
  systemd,
  jq,
  python3,
  gptfdisk,
  btrfs-progs,
  xfsprogs,
  devices,
  keyDirectory,
  image,
  pcrlockPolicy,
}:

let
  devicesFile = writeText "hkk-disk-plan.json" (builtins.toJSON devices);
in
writeShellApplication {
  name = "hkk-disk-init";

  runtimeInputs = [
    coreutils
    cryptsetup
    e2fsprogs
    util-linux
    systemd
    jq
    gptfdisk
    btrfs-progs
    xfsprogs
  ];

  text = lib.replaceStrings
    [ "@systemd@" "@pcrlockPolicy@" "@devices@" "@image@" "@keyDirectory@" "@python@" "@manager@" ]
    [ "${systemd}" pcrlockPolicy "${devicesFile}" image keyDirectory "${python3}/bin/python3" "${./manage.py}" ]
    (builtins.readFile ./init.sh);
}
