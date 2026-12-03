_:

{
  home.file = {
    ".claude/.markdownlint.json".source = ./markdownlint.json;
    ".claude/scripts/statusline-command.sh".source = ./scripts/statusline-command.sh;
    ".claude/rules/pstack-models.md".source = ./pstack-models.md;
  };

  programs.claude-code = {
    enable = true;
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
        command = "bash ~/.claude/scripts/statusline-command.sh";
        type = "command";
      };

      advisorModel = "fable";
      modelSettings = {
        claude-fable-5-1 = {
          effortLevel = "high";
        };
      };

      permissions = {
        defaultMode = "auto";
        allow = [
          "Bash(find:*)"
          "Bash(grep:*)"
          "Bash(rg:*)"
          "Bash(gh pr diff:*)"
          "Bash(gh pr list:*)"
          "Bash(gh pr view:*)"
          "Bash(codex:*)"
          "Bash(coderabbit review:*)"
          "Bash(obsidian-cli:*)"
        ];
        deny = [
          "Bash(rm -rf /)"
          "Bash(rm -rf /*)"
          "Bash(sudo *)"
        ];
      };
      skipAutoPermissionPrompt = true;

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
        SessionStart = [
        ];
      };

      enabledPlugins = {
        # LSP
        "gopls-lsp@claude-plugins-official" = true;
        "lua-lsp@claude-plugins-official" = true;
        "pyright-lsp@claude-plugins-official" = true;
        "rust-analyzer-lsp@claude-plugins-official" = true;
        "typescript-lsp@claude-plugins-official" = true;

        # 開発ワークフロー
        "chrome-devtools-mcp@chrome-devtools-plugins" = true;
        "claude-security@claude-plugins-official" = true;
        "crit@crit" = true;
        "ponytail@ponytail" = true;
        "pstack@cursor-plugins" = true;
        "skill-creator@claude-plugins-official" = true;

        # その他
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
      enableAllProjectMcpServers = true;

      agentPushNotifEnabled = true;
      inputNeededNotifEnabled = true;

      autoMemoryEnabled = false;
      autoCompactWindow = 400000;
      idleCompaction = false;
      cleanupPeriodDays = 365;
      promptSuggestionEnabled = false;
      showClearContextOnPlanAccept = true;
      skipWorkflowUsageWarning = true;
    };
  };
}
