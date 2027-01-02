{ config, ... }:
{
  services = {
    openssh = {
      enable = true;
      openFirewall = false;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        AuthenticationMethods = "publickey";
      };
    };

    tailscale = {
      enable = true;
      openFirewall = true;
      extraSetFlags = [ "--operator=suree" ];
    };

    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
      settings = {
        server.deny-interfaces = [ "docker0" ];
        publish = {
          disable-publishing = false;
          disable-user-service-publishing = false;
          publish-addresses = true;
        };
      };
    };

  };
  networking.firewall = {
    enable = true;
    interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts =
      config.services.openssh.ports;
  };
}
