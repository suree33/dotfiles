{ pkgs, ... }:
{
  systemd.user.services.den = {
    Unit = {
      Description = "den: personal pages and action relay (tailnet + den.sur33.com)";
      After = [ "network-online.target" ];
    };

    Service = {
      Type = "simple";
      WorkingDirectory = "%h/services/den";
      ExecStart = "${pkgs.bun}/bin/bun server.ts";
      EnvironmentFile = "%h/.config/den/env";
      Environment = [ "PORT=3140" ];
      Restart = "always";
      RestartSec = "5s";
    };

    Install.WantedBy = [ "default.target" ];
  };
}
