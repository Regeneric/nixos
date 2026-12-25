{ nixvirt, pkgs, self, ... }:

{
  imports = [
    ./network.nix
  ];

  sops.secrets."vm/hkk-vm/age.key" = {
    sopsFile = ./age.enc;
    format   = "binary";
    mode     = "0400";
  };

  sops.secrets."vm/hkk-vm/luks/cryptroot" = {
    sopsFile = ./luks/cryptroot.enc;
    format   = "binary";
    mode     = "0400";
  };

  virtualisation.libvirtd.qemu.vhostUserPackages = [ pkgs.virtiofsd ];

  virtualisation.libvirt.connections."qemu:///system" = {
    domains = [
      {
        restart = false;

        definition = nixvirt.lib.domain.writeXML {
          type = "kvm";
          name = "hkk-vm";
          uuid = "e83376bf-a6f1-426c-925c-e6eac17f3450";

          memory = {
            count = 8;
            unit  = "GiB";
          };

          # For VirtioFS
          memoryBacking = {
            source.type = "memfd";
            access.mode = "shared";
          };

          vcpu.count = 4;
          cpu.mode   = "host-passthrough";

          os = {
            type     = "hvm";
            arch     = "x86_64";
            machine  = "q35";
            firmware = "efi";
            boot     = [ { dev = "hd"; } { dev = "cdrom"; } ];
          };

          features = {
            acpi = {};
            apic = {};
          };

          devices = {
            disk = [
              {
                type   = "file";
                device = "disk";

                driver = {
                  name    = "qemu";
                  type    = "raw";
                  discard = "unmap";
                };

                target = {
                  dev = "vda";
                  bus = "virtio";
                };

                source.file = "/var/lib/hkk-vm/hkk-vm.img";
              }
              {
                type   = "file";
                device = "cdrom";

                driver = {
                  name = "qemu";
                  type = "raw";
                };

                target = {
                  dev = "sda";
                  bus = "sata";
                };

                source.file = import ../installer/nixos.nix {
                  inherit self;

                  host     = "hkk-vm";
                  platform = "x86_64-linux";
                };

                readonly = {};
              }
            ];

            filesystem = [
              {
                type        = "mount";
                accessmode  = "passthrough";
                driver.type = "virtiofs";
                binary.path = "${pkgs.virtiofsd}/bin/virtiofsd";
                source.dir  = "/run/secrets/vm/hkk-vm";
                target.dir  = "age.key";
                readonly    = {};
              }
              {
                type        = "mount";
                accessmode  = "passthrough";
                driver.type = "virtiofs";
                binary.path = "${pkgs.virtiofsd}/bin/virtiofsd";
                source.dir  = "${self.packages.x86_64-linux.hkk-install.vmSource}";
                target.dir  = "hkk-source";
                readonly    = {};
              }
            ];

            interface = {
              type           = "network";
              source.network = "hkk-vm";
              model.type     = "virtio";
              mac.address    = "52:54:00:00:00:01";
            };

            input = [
              {
                type = "tablet";
                bus  = "usb";
              }
            ];

            channel = [
              {
                type = "spicevmc";
                target = {
                  type = "virtio";
                  name = "com.redhat.spice.0";
                };
              }
              {
                type = "unix";
                target = {
                  type = "virtio";
                  name = "org.qemu.guest_agent.0";
                };
              }
            ];

            graphics = {
              type        = "spice";
              listen.type = "none";
              gl.enable   = true;
            };

            video.model = {
              type = "virtio";
              acceleration.accel3d = true;
            };

            tpm = {
              model   = "tpm-crb";
              backend = {
                type    = "emulator";
                version = "2.0";
              };
            };
          };
        };
      }
    ];

    pools = [
      {
        active = true;

        definition = nixvirt.lib.pool.writeXML {
          type = "dir";
          name = "hkk-vm";
          uuid = "316adbe8-2df6-47aa-b8f9-0e02449fd4c9";

          target.path = "/var/lib/hkk-vm";
        };

        volumes = [
          {
            definition = nixvirt.lib.volume.writeXML {
              name = "hkk-vm.img";

              capacity = {
                count = 40;
                unit  = "GiB";
              };

              allocation = {
                count = 0;
                unit  = "B";
              };

              target.format.type = "raw";
            };
          }
        ];
      }
    ];
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/hkk-vm 0750 root qemu-libvirtd -"
  ];
}