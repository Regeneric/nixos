{ config, lib, nixvirt, self, ... }:

let
  bridge = "br-hkk-vm";
  hostIP = "192.168.123.1";

  guest = {
    mac = "52:54:00:00:00:01";
    ip  = "192.168.123.2";
  };

  hostPiHole = config.networking.pihole.enable;
  allowDoT   = self.nixosConfigurations.hkk-vm.config.networking.pihole.enable;
  tcpPorts   = if allowDoT then "53" else "{ 53, 853 }";

  firewall = ../../modules/networking/firewall;

  rules = file: lib.replaceStrings
    [ "@bridge@" "@mac@" "@guestIP@" "@hostIP@" "@ifHostPiHole@" "@tcpPorts@" ]
    [ bridge guest.mac guest.ip hostIP (lib.optionalString (!hostPiHole) "# ") tcpPorts ]
    (builtins.readFile file);
in
{
  networking.networkmanager.unmanaged = [ "interface-name:${bridge}" ];

  networking.firewall = {
    filterForward     = true;
    extraInputRules   = rules (firewall + "/input/hkk-vm.nft");
    extraForwardRules = rules (firewall + "/forward/hkk-vm.nft");
  };

  virtualisation.libvirt.connections."qemu:///system".networks = [
    {
      active = true;

      definition = nixvirt.lib.network.writeXML {
        name = "hkk-vm";
        uuid = "cc3355ac-f973-47e1-a17c-9b7696385bba";

        forward.mode = "nat";
        bridge.name  = bridge;

        dns.forwarder = lib.optional hostPiHole {
          addr = config.containers.pihole.localAddress;
        };

        ip = {
          address   = hostIP;
          prefix    = 29;
          dhcp.host = guest;
        };
      };
    }
  ];
}