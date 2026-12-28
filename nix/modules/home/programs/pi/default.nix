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
  options.my.pi.classifierModel = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "pi-automode の分類モデル。null の場合は現在のセッションのモデルを使う。";
  };

  config = {
    my.pi.classifierModel = lib.mkIf (config.my.profile == "personal") "openai-codex/gpt-6-luna";

    programs.pi-coding-agent = {
      enable = true;
      package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi;

      # pi は起動時に lastChangelogVersion などを settings.json へ書き込む
      mutableSettings = true;

      settings = lib.mkMerge [
        {
          defaultTools = [ "+codemode" ];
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
        }
        (lib.mkIf (config.my.profile == "personal") {
          enabledModels = [
            "openai-codex/gpt-6.3-astra"
            "openkodo/deepseek-v4.1-flash-1214"
          ];
          # pi-codex-compaction は Pi のしきい値の 60%（約 400K トークン）で圧縮する
          compaction.modelOverrides = {
            "openai-codex/gpt-6.3-astra".reserveTokens = 200000;
            "openai-codex/gpt-6.2-sol".reserveTokens = 200000;
          };
        })
      ];
    };

    home = {
      # 既読情報と Nix で固定していないモデル選択だけを引き継ぐ。
      activation.piCodingAgentMutableSettings = lib.mkForce (
        lib.hm.dag.entryAfter [ "linkGeneration" ] (
          lib.hm.generators.mkImpureConfigMerger {
            inherit pkgs;
            format = "json";
            empty = "{}";
            mode = "600";
            path = "${cfg.configDir}/settings.json";
            staticSettings = (pkgs.formats.json { }).generate "pi-coding-agent-settings.json" cfg.settings;
            jqOperation = ''
              ($dynamic | with_entries(select(
                .key == "lastChangelogVersion" or .key == "extensionChangelogVersions" or
                .key == "defaultProvider" or .key == "defaultModel"
              ))) + $static
            '';
          }
        )
      );

      file = {
        ".pi/agent/models.json" = lib.mkIf (config.my.profile == "personal") {
          text = builtins.toJSON {
            providers.openai-codex.modelOverrides = {
              "gpt-6.3-astra".contextWindow = 872000;
              "gpt-6.2-sol".contextWindow = 872000;
            };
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
            fastClassifierMaxTokens = 2048;
          }
          // lib.optionalAttrs (config.my.pi.classifierModel != null) {
            inherit (config.my.pi) classifierModel;
          };
        };
        ".pi/agent/extensions" = {
          source = ./agent/extensions;
          recursive = true;
        };
      };
    };
  };
}
