{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.programs.pi-coding-agent;
in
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
        # pi-codex-compaction は Pi のしきい値の 60%（約 400K トークン）で圧縮する
        "openai-codex/gpt-6.3-astra".reserveTokens = 200000;
        "openai-codex/gpt-6.2-sol".reserveTokens = 200000;
      };
      notices = {
        cacheMisses = true;
        compactionCosts = true;
      };
      enableInstallTelemetry = false;
      hideThinkingBlock = true;
      autocompleteMaxVisible = 15;
      terminal.showTerminalProgress = true;
      theme = "light/dark";

      packages = [
        "npm:pi-web-access"
        "npm:pi-lens"
        "npm:pi-intercom"
        "npm:pi-extmgr"
        "npm:pi-fast"
        "npm:@czottmann/pi-automode"
        "https://github.com/earendil-works/pi-claude-code"
        "https://github.com/michael-denyer/pstack-claude"
        # リクエストを書き換える拡張の後に読み込む
        "npm:pi-codex-compaction"
      ];
    };
  };

  # 標準のマージは宣言から外した設定やパッケージも残すため、既読情報だけを引き継ぐ。
  home.activation.piCodingAgentMutableSettings = lib.mkForce (
    lib.hm.dag.entryAfter [ "linkGeneration" ] (
      lib.hm.generators.mkImpureConfigMerger {
        inherit pkgs;
        format = "json";
        empty = "{}";
        mode = "600";
        path = "${cfg.configDir}/settings.json";
        staticSettings = (pkgs.formats.json { }).generate "pi-coding-agent-settings.json" cfg.settings;
        jqOperation = ''
          $static + ($dynamic | with_entries(
            select(.key == "lastChangelogVersion" or .key == "extensionChangelogVersions")
          ))
        '';
      }
    )
  );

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
        fastClassifierMaxTokens = 2048;
      };
    };
    ".pi/agent/extensions" = {
      source = ./agent/extensions;
      recursive = true;
    };
    # pstack は claude-code プロバイダーを知らず、opus などを anthropic/* に解決する
    ".pi/agent/pstack-models.md".text = ''
      pi models: opus=claude-code/claude-opus-5-6, sonnet=claude-code/claude-sonnet-5-6, fable=claude-code/claude-fable-5-2, haiku=claude-code/claude-haiku-5-5
    '';
  };
}
