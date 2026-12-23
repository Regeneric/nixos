{ config, lib, nixvirt, self, ... }:

let
  hostPiHole = config.networking.pihole.enable;
  allowDoT   = self.nixosConfigurations.hkk-vm.config.networking.pihole.enable;    # Allow VM guest to use their own DoT 

  guest = ''iifname "br-hkk-vm" ether saddr 52:54:00:00:00:01'';
  guestIPv4 = "${guest} ip saddr 192.168.123.2";
in
{
  networking.networkmanager.unmanaged = [ "interface-name:br-hkk-vm" ];

  networking.firewall = {
    filterForward = true;

    # Those rules, basically, decides how guest can communicate with a DNS server
    extraInputRules = ''
      ${guest} udp sport 68 udp dport 67 accept
      ${guestIPv4} ip daddr 192.168.123.1 meta l4proto { tcp, udp } th dport 53 accept
    '';

    extraForwardRules = lib.optionalString hostPiHole ''
      ${guestIPv4} udp dport { 53, 853 } reject
      ${guestIPv4} tcp dport ${if allowDoT then "53" else "{ 53, 853 }"} reject
    '' + ''
      ${guestIPv4} accept
    '';
  };

  virtualisation.libvirt.connections."qemu:///system".networks = [
    {
      active = true;

      definition = nixvirt.lib.network.writeXML {
        name = "hkk-vm";
        uuid = "cc3355ac-f973-47e1-a17c-9b7696385bba";

        forward.mode = "nat";
        bridge.name  = "br-hkk-vm";

        dns.forwarder = lib.optional hostPiHole {
          addr = config.containers.pihole.localAddress;
        };

        ip = {
          address = "192.168.123.1";
          prefix  = 29;

          dhcp.host = {
            mac = "52:54:00:00:00:01";
            ip  = "192.168.123.2";
          };
        };
      };
    }
  ];
}