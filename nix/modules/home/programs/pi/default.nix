{
  pkgs,
  inputs,
  ...
}:
let
  luna = {
    model = "openai-codex/gpt-5.6-luna";
    thinking = "max";
  };
in
{
  programs.pi-coding-agent = {
    enable = true;
    package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi;
    # pi は起動時に lastChangelogVersion などを settings.json へ書き込む
    mutableSettings = true;
    settings = {
      defaultProvider = "claude-code";
      defaultModel = "claude-opus-5-5";
      defaultThinkingLevel = "medium";
      enabledModels = [
        "openai-codex/gpt-5.6-luna"
        "opencode-go/glm-5.3-flash"
      ];
      hideThinkingBlock = true;
      autocompleteMaxVisible = 15;
      terminal.showTerminalProgress = true;
      theme = "light/dark";

      packages = [
        "npm:pi-subagents"
        "npm:pi-web-access"
        "npm:pi-lens"
        "npm:pi-btw"
        "npm:pi-intercom"
        "npm:pi-extmgr"
      ];

      subagents.agentOverrides = {
        scout = luna;
        researcher = luna;
        evidence-auditor = luna;
        reviewer = luna;
        worker = luna;
        oracle = {
          model = "openai-codex/gpt-5.6-sol";
          thinking = "high";
        };
      };
    };
  };

  home.file = {
    ".pi/agent/extensions" = {
      source = ./agent/extensions;
      recursive = true;
    };
    ".pi/agent/prompts" = {
      source = ./agent/prompts;
      recursive = true;
    };
  };
}
