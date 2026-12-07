{ pkgs, inputs, ... }:
let
  localPkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  systemd.user.services.firecrawl-local = {
    Unit = {
      Description = "Firecrawl Local API for Hermes web_extract";
      Wants = [ "network-online.target" ];
      After = [ "network-online.target" ];
    };

    Service = {
      Type = "simple";
      ExecStart = "${localPkgs.firecrawl-local}/bin/firecrawl-local serve --host 127.0.0.1 --port 3002";
      EnvironmentFile = "-%h/.config/firecrawl-cloud/firecrawl-local.env";
      Environment = [
        "FIRECRAWL_CLOUD=auto"
        "FIRECRAWL_CHROME_PATH=/usr/bin/google-chrome"
      ];
      Restart = "on-failure";
      RestartSec = "10s";
    };

    Install.WantedBy = [ "default.target" ];
  };
}
