{ config, pkgs, ... }:
{
  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
    daemon.settings = {
      ip = "127.0.0.1";
      default-network-opts.bridge."com.docker.network.bridge.host_binding_ipv4" = "127.0.0.1";
    };
  };

  # Docker の DNAT はホスト宛ての INPUT ルールを通らない。
  networking.nftables = {
    enable = true;
    tables.quokka-containers = {
      family = "inet";
      content = ''
        chain forward {
          type filter hook forward priority -10; policy accept;
          ct state established,related accept
          iifname { "lo", "${config.services.tailscale.interfaceName}", "docker0", "br-*" } accept
          oifname { "docker0", "br-*" } ct status dnat drop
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
}
