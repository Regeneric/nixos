# Run from the repository root with the pinned flake inputs (see README.md).
{ pkgs, nixos-raspberrypi, lanzaboote }:

let
  # Exercise the actual installer scripts with small, inert boot payloads.
  src = nixos-raspberrypi + "/modules/system/boot/loader/raspberrypi/generational";
  script = name: replacements: pkgs.replaceVarsWith {
    src = src + "/${name}.sh";
    isExecutable = true;
    replacements = {
      inherit (pkgs) bash;
      path = pkgs.lib.makeBinPath [ pkgs.coreutils pkgs.gnused ];
    } // replacements;
  };
  firmware = pkgs.runCommand "test-firmware" {} ''
    mkdir -p "$out/share/raspberrypi/boot"
    echo test > "$out/share/raspberrypi/boot/bootcode.bin"
  '';
  builder = script "nixos-generations-builder" {
    nixosGenerationsDir = "nixos";
    installFirmwareBuilder = script "install-firmware" {
      inherit firmware;
      configTxt = pkgs.writeText "config.txt" ''
        [all]
        kernel=kernel.img
        os_prefix=nixos/default/
        initramfs initrd followkernel
      '';
    };
    nixosGenBuilder = script "kernelboot-gen-builder" {
      installDeviceTree = script "install-device-tree" { inherit firmware; };
    };
  };

  lzbt = lanzaboote.packages.x86_64-linux.lzbt;
  loader = pkgs.writeText "loader.conf" "timeout 3\n";
  hook = pkgs.writeShellScriptBin "lzbt" ''
    ${lzbt}/bin/lzbt install --systemd ${pkgs.systemd} --systemd-boot-loader-config ${loader} \
      --private-key=/nix/var/secrets/secureboot/keys/db/db.key --public-key=/nix/var/secrets/secureboot/keys/db/db.pem
  '';
  root = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
  pi = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
  efi = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
  generation = isPi:
    let
      system = if isPi then "aarch64-linux" else "x86_64-linux";
      installer = if isPi then "${builder} -g 10 -f /boot/firmware -c" else "${hook}/bin/lzbt";
      plan = import ../plan.nix {
        inherit (pkgs) lib;
        host = "test";
        efiMountPoint = "/boot";
        disks.test.content = {
          type = "gpt";
          partitions = {
            boot = {
              type = if isPi then "0700" else "EF00";
              uuid = if isPi then pi else efi;
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = if isPi then "/boot/firmware" else "/boot";
              };
            };
            root = {
              uuid = root;
              content = {
                type = "luks";
                name = "cryptroot";
                content = {
                  type = "btrfs";
                  subvolumes = builtins.mapAttrs (name: mountpoint: { inherit name mountpoint; }) {
                    "@root" = "/";
                    "@home" = "/home";
                    "@nix" = "/nix";
                    "@snapshots" = "/.snapshots";
                    "@home_snapshots" = "/home/.snapshots";
                  };
                };
              };
            };
          };
        };
      };
    in pkgs.runCommand "test-generation-${system}" {} ''
      mkdir -p "$out"/{hkk-restore,bin,dtbs/broadcom,dtbs/overlays}
      echo '${builtins.toJSON plan}' > "$out/hkk-restore/host.json"
      echo 1 > "$out/hkk-restore-version"
      echo "export INSTALL_BOOTLOADER='${installer}'" > "$out/bin/switch-to-configuration"
      echo test > "$out/init"
      chmod +x "$out/init" "$out/bin/switch-to-configuration"
      echo kernel > "$out/kernel"
      echo initrd > "$out/initrd"
      echo quiet > "$out/kernel-params"
      echo dtb > "$out/dtbs/broadcom/bcm2712-rpi-500.dtb"
      echo overlay > "$out/dtbs/overlays/vc4-kms-v3d.dtbo"
      echo test > "$out/dtbs/overlays/README"
      cat > "$out/boot.json" <<EOF
      {"org.nixos.bootspec.v1":{"system":"${system}","toplevel":"$out","init":"$out/init",
      "kernel":"$out/kernel","initrd":"$out/initrd","kernelParams":["quiet"],"label":"Test"},
      "org.nixos.specialisation.v1":{}}
      EOF
    '';
  piGen = generation true;
  efiGen = generation false;
  deps = pkgs.closureInfo { rootPaths = [ piGen efiGen ]; };
in
pkgs.testers.runNixOSTest {
  name = "hkk-restore";
  nodes.machine = { ... }: {
    virtualisation.memorySize = 2048;
    virtualisation.diskSize = 4096;
    boot.kernelModules = [ "loop" "dm_crypt" "vfat" "btrfs" ];
    environment.systemPackages = with pkgs; [
      (import ../. { inherit pkgs; })
      gptfdisk dosfstools jq btrfs-progs cryptsetup openssl sbsigntool e2fsprogs expect
    ];
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed("bash ${./vm.sh} ${deps} ${piGen} ${efiGen} ${root} ${pi} ${efi}")
  '';
}
