{ self, host, platform }:

with (self.inputs.nixpkgs.lib.nixosSystem {
  system = platform;

  modules = [
    ({ lib, modulesPath, pkgs, ... }: {
      imports = [
        (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
      ];

      boot.loader.timeout = lib.mkForce 0;

      systemd.mounts = [
        {
          what    = "age.key";
          where   = "/run/host-secrets";
          type    = "virtiofs";
          options = "ro,nodev,nosuid,noexec";
        }
        {
          what    = "hkk-source";
          where   = "/run/hkk-source";
          type    = "virtiofs";
          options = "ro,nodev,nosuid,noexec";
        }
      ];

      systemd.services = {
        "getty@tty1".enable  = false;
        "autovt@tty1".enable = false;

        hkk-install = {
          description = "Install ${host} on the virtual disk";
          wantedBy    = [ "multi-user.target" ];
          requires    = [ "dev-vda.device" ];
          wants       = [ "network-online.target" ];
          after       = [ "dev-vda.device" "network-online.target" ];
          path        = [ pkgs.util-linux ];

          unitConfig.RequiresMountsFor = "/run/host-secrets /run/hkk-source";

          serviceConfig = {
            Type           = "simple";
            TTYPath        = "/dev/tty1";
            StandardInput  = "tty";
            StandardOutput = "tty";
            StandardError  = "tty";
            Restart        = "no";
          };

          script = ''
            signatures=$(wipefs --no-act --noheadings --output TYPE /dev/vda)
            devices=$(lsblk --raw --noheadings --output NAME /dev/vda)

            if [[ -n "$signatures" || "$devices" != "vda" ]]; then
              echo "Existing disk layout detected. Installation cancelled." >&2;
              exit 1
            fi

            if [[ ! -s /run/host-secrets/age.key || ! -r /run/host-secrets/age.key ]]; then
              echo "Missing or unreadable age key at /run/host-secrets/age.key" >&2
              exit 1
            fi

            exec ${lib.getExe self.packages.${platform}.hkk-install.vm} ${lib.escapeShellArg host} --auto-install
          '';
        };
      };
    })
  ];
}).config;

"${system.build.isoImage}/${image.filePath}"