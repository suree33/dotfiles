{
  pkgs,
  inputs,
  ...
}:
{
  programs.pi-coding-agent = {
    enable = true;
    package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi;

    # pi は起動時に lastChangelogVersion などを settings.json へ書き込む
    mutableSettings = true;

    settings = {
      defaultProvider = "claude-code";
      defaultModel = "claude-opus-5-6";
      defaultThinkingLevel = "medium";
      modelThinkingLevels = {
        "claude-code/claude-opus-5-6" = "high";
        "claude-code/claude-fable-5-2" = "high";
        "openai-codex/gpt-6.3-astra" = "medium";
      };
      enabledModels = [
        "openai-codex/gpt-6.3-astra"
        "claude-code/claude-fable-5-2"
        "claude-code/claude-opus-5-6"
        "claude-code/claude-sonnet-5-6"
        "openai-codex/gpt-6.2-sol"
      ];
      defaultTools = [ "+codemode" ];
      compaction.modelOverrides = {
        "claude-code/claude-fable-5-2".reserveTokens = 600000;
        "claude-code/claude-opus-5-6".reserveTokens = 600000;
        "claude-code/claude-sonnet-5-6".reserveTokens = 600000;
        "openai-codex/gpt-6.3-astra".reserveTokens = 472000;
        "openai-codex/gpt-6.2-sol".reserveTokens = 472000;
      };
      notices = {
        cacheMisses = true;
        compactionCosts = true;
      };
      hideThinkingBlock = true;
      autocompleteMaxVisible = 15;
      terminal.showTerminalProgress = true;
      theme = "light/dark";

      packages = [
        "npm:pi-web-access"
        "npm:pi-lens"
        "npm:pi-btw"
        "npm:pi-intercom"
        "npm:pi-extmgr"
        "npm:@czottmann/pi-automode"
        "https://github.com/earendil-works/pi-claude-code"
        "https://github.com/michael-denyer/pstack-claude"
        # pi-lens より前に置くと、圧縮直後のリクエストが中断することがある
        "npm:@ogulcancelik/pi-codex-compaction"
      ];
    };
  };

  home.file = {
    ".pi/agent/models.json".text = builtins.toJSON {
      providers.openai-codex.modelOverrides = {
        "gpt-6.3-astra".contextWindow = 872000;
        "gpt-6.2-sol".contextWindow = 872000;
      };
    };
    ".pi/agent/web-search.json".text = builtins.toJSON {
      searchRouting = {
        providers = [
          "keenable"
          "exa"
          "openai"
        ];
        fallbackOn = [
          "unsupported"
          "transient"
          "quota"
          "network"
          "invalid-response"
          "empty"
        ];
      };
    };
    ".pi/agent/extensions/pi-automode/config.json".text = builtins.toJSON {
      autoMode = {
        classifierModel = "claude-code/claude-sonnet-5-6";
        # Sonnet 5.6 は思考を無効にできず、既定の 512 では判定を返す前に出力が打ち切られることがある
        fastClassifierMaxTokens = 2048;
      };
    };
    ".pi/agent/extensions" = {
      source = ./agent/extensions;
      recursive = true;
    };
    ".pi/agent/prompts" = {
      source = ./agent/prompts;
      recursive = true;
    };
    # pstack は claude-code プロバイダーを知らず、opus などを anthropic/* に解決する
    ".pi/agent/pstack-models.md".text = ''
      pi models: opus=claude-code/claude-opus-5-6, sonnet=claude-code/claude-sonnet-5-6, fable=claude-code/claude-fable-5-2, haiku=claude-code/claude-haiku-5-5
    '';
  };
}
