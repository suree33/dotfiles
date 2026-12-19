{ config, lib, ... }:

{
  options.my.claudeCode.wrapStatusLine = lib.mkOption {
    type = lib.types.functionTo lib.types.str;
    default = command: command;
    description = "statusLine のコマンドを包む関数。別のツールに入力を渡すときに使う。";
  };

  config.home.file = lib.mkIf config.programs.claude-code.enable {
    ".claude/.markdownlint.json".source = ./markdownlint.json;
    ".claude/scripts/statusline-command.sh".source = ./scripts/statusline-command.sh;
    ".claude/rules/pstack-models.md".source = ./pstack-models.md;
    ".claude/rules/claude-code-settings.md".source = ./claude-code-settings.md;
  };

  config.programs.claude-code = {
    package = null;
    context = ./CLAUDE.md;
    hooks."filter-test-output.sh" = ./hooks/filter-test-output.sh;

    settings = {
      "$schema" = "https://json.schemastore.org/claude-code-settings.json";

      language = "日本語";
      theme = "auto";
      tui = "fullscreen";
      outputStyle = "Concise";
      statusLine = {
        command = config.my.claudeCode.wrapStatusLine "bash ~/.claude/scripts/statusline-command.sh";
        type = "command";
      };

      advisorModel = "fable";

      permissions = {
        defaultMode = "auto";
        allow = [
          "Bash(grep:*)"
          "Bash(gh pr diff:*)"
          "Bash(gh pr list:*)"
          "Bash(gh pr view:*)"
          "Bash(obsidian-cli:*)"
          # codex は --dangerously-bypass-approvals-and-sandbox などで read-only を外せるため許可ルールに置かない。
        ];
        deny = [
          "Bash(rm -rf /)"
          "Bash(rm -rf /*)"
          "Bash(sudo *)"
        ];
      };

      hooks = {
        PreToolUse = [
          {
            matcher = "Bash";
            hooks = [
              {
                type = "command";
                command = "~/.claude/hooks/filter-test-output.sh";
              }
            ];
          }
        ];
      };

      enabledPlugins = {
        "gopls-lsp@claude-plugins-official" = true;
        "lua-lsp@claude-plugins-official" = true;
        "pyright-lsp@claude-plugins-official" = true;
        "rust-analyzer-lsp@claude-plugins-official" = true;
        "typescript-lsp@claude-plugins-official" = true;

        "chrome-devtools-mcp@chrome-devtools-plugins" = true;
        "claude-security@claude-plugins-official" = true;
        "crit@crit" = true;
        "ponytail@ponytail" = true;
        "pstack@cursor-plugins" = true;
        "skill-creator@claude-plugins-official" = true;

        "eli5@claude-community" = true;
        "i-have-adhd@i-have-adhd" = true;
        "yomiyasu@yomiyasu" = true;
      };
      extraKnownMarketplaces = {
        chrome-devtools-plugins = {
          source = {
            source = "github";
            repo = "ChromeDevTools/chrome-devtools-mcp";
          };
          autoUpdate = true;
        };
        claude-community = {
          source = {
            source = "github";
            repo = "anthropics/claude-plugins-community";
          };
          autoUpdate = true;
        };
        crit = {
          source = {
            source = "github";
            repo = "tomasz-tomczyk/crit";
          };
          autoUpdate = true;
        };
        cursor-plugins = {
          source = {
            source = "github";
            repo = "cursor/plugins";
          };
          autoUpdate = true;
        };
        i-have-adhd = {
          source = {
            source = "github";
            repo = "ayghri/i-have-adhd";
          };
          autoUpdate = true;
        };
        ponytail = {
          source = {
            source = "github";
            repo = "DietrichGebert/ponytail";
          };
          autoUpdate = true;
        };
        yomiyasu = {
          source = {
            source = "github";
            repo = "nanaism/yomiyasu";
          };
          autoUpdate = true;
        };
      };
      env = {
        FORCE_AUTOUPDATE_PLUGINS = "1";
        CLAUDE_CODE_EXPERIMENTAL_CODE_MODE = "1";
      };
      # プロジェクトの .mcp.json にある MCP サーバーは自動承認しない（enableAllProjectMcpServers を置かない）。

      agentPushNotifEnabled = true;
      inputNeededNotifEnabled = true;

      autoMemoryEnabled = false;
      autoCompactWindow = 400000;
      idleCompaction = false;
      cleanupPeriodDays = 365;
      promptSuggestionEnabled = false;
      skipWorkflowUsageWarning = true;
    };
  };
}
