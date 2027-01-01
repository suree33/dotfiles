{ pkgs, inputs, ... }:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  programs.t3code = {
    enable = true;
    package = llmAgents.t3code;
    server.enable = true;
  };

  systemd.user.services.t3code.Service = {
    StandardOutput = "null";
    StandardError = "journal";
  };
}
