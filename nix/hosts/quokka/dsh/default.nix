{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  port = "3080";
  publicHost = "dsh.sur33.com";

  start = pkgs.writeShellScript "dsh-web" ''
    set -euo pipefail
    tailnet_host=$(tailscale status --json | ${pkgs.jq}/bin/jq -er '.Self.DNSName | rtrimstr(".")')
    exec ${llmAgents.dsh}/bin/dsh --profile web --no-open \
      --host 127.0.0.1 --port ${port} \
      --trusted-host "$tailnet_host" \
      --trusted-host "${publicHost}" \
      --public-url "https://${publicHost}/"
  '';
in
{
  systemd.user.services.dsh = {
    Unit = {
      Description = "dsh Web UI (${publicHost} via cloudflare tunnel, tailnet via tailscale serve)";
      After = [ "network-online.target" ];
    };

    Service = {
      Type = "simple";
      WorkingDirectory = "%h";
      ExecStart = "${start}";
      EnvironmentFile = "%h/.config/dsh/env";
      # NixOS では systemd の PATH にシステムと Home Manager の両方が入る。
      Environment = lib.optional (
        !config.submoduleSupport.enable
      ) "PATH=%h/.nix-profile/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin";
      Restart = "always";
      RestartSec = "5s";
    };

    Install.WantedBy = [ "default.target" ];
  };
}
