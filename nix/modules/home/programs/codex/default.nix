{ lib, pkgs, ... }:

{
  programs.git.settings.hook.codex-attribution = {
    event = "prepare-commit-msg";
    command = ''test -z "$CODEX_THREAD_ID" || ${lib.getExe pkgs.python3} -I ${./prepare-commit-msg.py}'';
  };

  # openai/codex#32658 修正後は programs.codex.rules へ移す
  home.activation.codexRules = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -Dm644 ${./home-manager.rules} "$HOME/.codex/rules/home-manager.rules"
  '';

  programs.codex = {
    enable = true;
    package = null;
    mutableSettings = true;

    settings = {
      developer_instructions = ''
        When you create a git commit, let the prepare-commit-msg hook add the Codex co-author trailer with the model and reasoning effort. If the hook is unavailable, append this trailer exactly once:

        Co-authored-by: Codex <noreply@openai.com>

        Do not add it when only proposing a commit. Add it only to commits you actually create.'';
      web_search = "live";
      approvals_reviewer = "auto_review";
      service_tier = "default";

      features = {
        default_mode_request_user_input = true;
        prevent_idle_sleep = true;
        network_proxy = true;
      };

      feedback.enabled = false;

      mcp_servers = {
        chrome-devtools = {
          command = "npx";
          args = [ "chrome-devtools-mcp@latest" ];
        };
      };

      default_permissions = "workspace-net";
      permissions.workspace-net = {
        extends = ":workspace";
        workspace_roots = {
          "~/Documents/" = true;
          "~/dotfiles/" = true;
          "~/services/" = true;
          "~/.codex/" = true;
        };
        network = {
          enabled = true;
          domains."*" = "allow";
        };
      };

      tui.status_line = [
        "model-with-reasoning"
        "current-dir"
        "git-branch"
        "context-remaining"
        "five-hour-limit"
        "weekly-limit"
        "codex-version"
        "total-output-tokens"
      ];
    };
  };
}
