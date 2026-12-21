# The first boot precedes enrollment of the age and Secure Boot key stores.
# The installed repository retains the normal post-migration configuration.
flake:
builtins.mapAttrs (host: _:
  let system = flake.nixosConfigurations.${host}; in
  if system.config.hkk.sops.tpm.enable || system.config.hkk.secureBoot.tpm.enable then
    system.extendModules {
      modules = [
        ({ lib, ... }: {
          hkk.sops.tpm.enable = lib.mkForce false;
          hkk.secureBoot.tpm.enable = lib.mkForce false;
        })
      ];
    }
  else system
) (import ./targets.nix)
