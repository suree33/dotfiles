{ pkgs, inputs, ... }:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  port = "3080";

  # tailnet のホスト名を repo に書かないよう、起動時に tailscale から読む
  start = pkgs.writeShellScript "dsh-web" ''
    set -euo pipefail
    host=$(tailscale status --json | ${pkgs.jq}/bin/jq -er '.Self.DNSName | rtrimstr(".")')
    exec ${llmAgents.dsh}/bin/dsh --profile web --no-open \
      --host 127.0.0.1 --port ${port} \
      --trusted-host "$host" \
      --public-url "https://$host:${port}/"
  '';
in
{
  systemd.user.services.dsh = {
    Unit = {
      Description = "dsh Web UI (tailnet via tailscale serve)";
      After = [ "network-online.target" ];
    };

    Service = {
      Type = "simple";
      WorkingDirectory = "%h";
      ExecStart = "${start}";
      EnvironmentFile = "%h/.config/dsh/env";
      Environment = [
        "PATH=%h/.nix-profile/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin"
      ];
      Restart = "always";
      RestartSec = "5s";
    };

    Install.WantedBy = [ "default.target" ];
  };
}
