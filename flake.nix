{
  description = "NixOS hkk configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/develop";

    nixvirt.url = "github:AshleyYakeley/NixVirt/v0.6.0";
    nixvirt.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/master";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    lanzaboote.url = "github:nix-community/lanzaboote/master";
    lanzaboote.inputs.nixpkgs.follows = "nixpkgs";

    plasma-manager.url = "github:nix-community/plasma-manager";
    plasma-manager.inputs.nixpkgs.follows = "nixpkgs";
    plasma-manager.inputs.home-manager.follows = "home-manager";

    obsidian-extensions.url = "github:karaolidis/nix-obsidian-extensions";
    obsidian-extensions.inputs.nixpkgs.follows = "nixpkgs";

    vscode-extensions.url = "github:nix-community/nix-vscode-extensions";
    vscode-extensions.inputs.nixpkgs.follows = "nixpkgs";

    caelestia-shell.url = "github:caelestia-dots/shell";
    caelestia-shell.inputs.nixpkgs.follows = "nixpkgs";
    
    caelestia-shell.inputs.quickshell.url = "github:quickshell-mirror/quickshell";
    caelestia-shell.inputs.quickshell.inputs.nixpkgs.follows = "nixpkgs";

    qylock.url = "github:Darkkal44/qylock";
    qylock.inputs.nixpkgs.follows = "nixpkgs";

    # Mostly for VMs
    xwayclip.url = "github:so1ve/xwayclip";
    xwayclip.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    nixos-raspberrypi,
    nixvirt,
    home-manager,
    disko,
    sops-nix,
    lanzaboote,
    plasma-manager,
    obsidian-extensions,
    vscode-extensions,
    caelestia-shell,
    qylock,
    xwayclip
  }:
  let
    patchedLanzaboote = nixpkgs.legacyPackages.x86_64-linux.applyPatches {
      name    = "lanzaboote-strict";
      src     = lanzaboote.outPath;
      patches = [ ./patches/lanzaboote.patch ];
    };

    lanzabooteModule = { pkgs, lib, ... }: {
      imports = [ "${patchedLanzaboote}/nix/modules/lanzaboote.nix" ];
      boot.lanzaboote.package = lib.mkDefault lanzaboote.packages.${pkgs.stdenv.hostPlatform.system}.lzbt;
    };

    mkHost = name: nixpkgs.lib.nixosSystem {
      specialArgs = {
          inherit self nixvirt;
        } 
        // nixpkgs.lib.optionalAttrs (name == "hkk-pc") {
          hkkRescueConfig = self.nixosConfigurations.hkk-rescue.config;
        }
        // nixpkgs.lib.optionalAttrs (name == "hkk-pi") {
          inherit nixos-raspberrypi;
        };

      modules = [
        ./hosts/${name}
        home-manager.nixosModules.home-manager
        disko.nixosModules.disko
        sops-nix.nixosModules.sops
        (if name == "hkk-pi" then lanzaboote.nixosModules.lanzaboote else lanzabooteModule)

        {
          nixpkgs.overlays = [
            obsidian-extensions.overlays.default
            vscode-extensions.overlays.default
          ];

          home-manager.extraSpecialArgs.caelestiaShell = caelestia-shell;

          home-manager.sharedModules = [
            plasma-manager.homeModules.plasma-manager
            
            xwayclip.homeManagerModules.default
            caelestia-shell.homeManagerModules.default
          ];
        }
      ];
    };
  in
  {
    nixosConfigurations = nixpkgs.lib.genAttrs [
      "hkk-vm"
      "hkk-tp"
      "hkk-pc"
      "hkk-pi"
    ] mkHost // {
      hkk-rescue = nixpkgs.lib.nixosSystem {
        specialArgs.hkkPcRestorePlan = self.nixosConfigurations.hkk-pc.config.system.build.hkkRestorePlan;

        modules = [
          ./hosts/hkk-rescue
          lanzabooteModule
        ];
      };
    };
  
    devShells = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (system:
      let
        pkgs = nixpkgs.legacyPackages.${system}.extend vscode-extensions.overlays.default;
        lib  = nixpkgs.lib;

        codium = import ./home/programs/vscodium/launcher.nix {
          inherit pkgs;
          profile = ./home/programs/vscodium/profiles/nixos.nix;
        };
      in
      {
        # Repo specific VSCodium extensions
        default = pkgs.mkShellNoCC {
          packages = [ codium self.packages.${system}.hkk-update ];
        };
        # Dev environments can be added here
      } // (import ./development/rpi-pico { inherit lib pkgs; })
        // (import ./development/rpi { inherit lib pkgs; })
    );


    packages.aarch64-linux.hkk-update = import ./packages/hkk-update {
      pkgs = nixpkgs.legacyPackages.aarch64-linux;
    };

    packages.aarch64-linux.hkk-install = import ./packages/hkk-install {
      inherit self;
      system = "aarch64-linux";
    };

    packages.x86_64-linux = {
      hkk-update = import ./packages/hkk-update {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
      };
      hkk-install = import ./packages/hkk-install { inherit self; };
      hkk-restore = import ./packages/hkk-restore {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
      };
    };
  };
}