{
  config,
  pkgs,
  lib,
  ...
}:
let
  ports = config.quokka.tailnetPorts;
  tailnet = config.services.tailscale.interfaceName;
in
{
  options.quokka.tailnetPorts = lib.mkOption {
    type = lib.types.listOf lib.types.port;
    default = [ ];
    description = "TCP host ports to expose on the tailnet.";
  };
  config = {
    virtualisation.docker = {
      enable = true;
      enableOnBoot = true;
      daemon.settings = lib.mkIf (ports == [ ]) {
        ip = "127.0.0.1";
        default-network-opts.bridge."com.docker.network.bridge.host_binding_ipv4" = "127.0.0.1";
      };
    };

    systemd.services.docker = {
      requires = [ "nftables.service" ];
      after = [ "nftables.service" ];
    };

    # Docker の DNAT はホスト宛ての INPUT ルールを通らない。
    networking.firewall.interfaces.${tailnet}.allowedTCPPorts = ports;
    networking.nftables = {
      enable = true;
      tables.quokka-containers = {
        family = "inet";
        content = ''
          chain forward {
            type filter hook forward priority -10; policy accept;
            ct state established,related accept
            iifname { "lo", "docker0", "br-*" } accept
            ${lib.optionalString (ports != [ ]) ''
              iifname "${tailnet}" oifname { "docker0", "br-*" } ct status dnat meta l4proto tcp ct original proto-dst { ${
                lib.concatMapStringsSep ", " toString ports
              } } accept
            ''}
            oifname { "docker0", "br-*" } drop
            iifname "${tailnet}" drop
            oifname "${tailnet}" drop
          }
        '';
      };
    };

    users.users.suree.extraGroups = [
      "docker"
      "video"
      "render"
    ];
    environment.systemPackages = with pkgs; [
      rsync
      unzip
    ];
  };
}
