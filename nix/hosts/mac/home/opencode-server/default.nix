{ llmAgents, ... }:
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
