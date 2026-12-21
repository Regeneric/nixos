# Offline recovery tests

Run the following command from the repository root on x86_64 Linux with KVM and the Nix flake feature enabled.

```sh
nix build --no-link -L --impure --expr '
  let
    f = builtins.getFlake (toString ./.);
    pkgs = import f.inputs.nixpkgs {};
  in import ./packages/hkk-restore/tests {
    inherit pkgs;
    inherit (f.inputs) nixos-raspberrypi lanzaboote;
  }'
```

The NixOS test creates a temporary GPT disk inside QEMU. The disk contains two VFAT partitions and an encrypted Btrfs filesystem. All keys, boot payloads and profiles are test fixtures. The test runs Lanzaboote with plain and LUKS-protected signing keys and the pinned Raspberry Pi installer scripts with native test dependencies. It exercises offline repair, interrupted publication, session handling and combined snapshot recovery up to the pending boot verification step.

The test does not boot the generated payloads. Hardware validation requires an AArch64 rescue system with the updated package, the recovery plan exported by `system.build.hkkRestorePlan`, and an installed generation containing the matching plan. After offline recovery, verify the firmware selection, the running generation, mounted subvolume IDs and the result of `hkk-restore-verify.service` on the target.
