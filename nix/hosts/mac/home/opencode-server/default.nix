{ pkgs, inputs, ... }:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  launchd.agents.opencode-server-for-hex = {
    enable = true;
    config = {
      ProgramArguments = [
        "${llmAgents.opencode2}/bin/opencode2"
        "service"
        "start"
      ];
      RunAtLoad = true;
      StartInterval = 600;
    };
  };
}
