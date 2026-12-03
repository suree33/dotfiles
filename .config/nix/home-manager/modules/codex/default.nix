{ lib, pkgs, ... }:

let
  gitAttribution = ./plugins/git-attribution;
  # Codex はプラグインの version が変わらないとキャッシュを更新しないので、内容のハッシュを使う
  gitAttributionManifest = builtins.toJSON {
    name = "git-attribution";
    version = builtins.substring 0 12 (builtins.hashString "sha256" "${gitAttribution}");
    description = "Add Codex commit attribution trailers.";
    hooks = "./hooks/hooks.json";
    interface.displayName = "Git Attribution";
  };
  marketplaceManifest = builtins.toJSON {
    name = "dotfiles";
    interface.displayName = "dotfiles";
    plugins = [
      {
        name = "git-attribution";
        source = {
          source = "local";
          path = "./plugins/git-attribution";
        };
        policy = {
          installation = "INSTALLED_BY_DEFAULT";
          authentication = "ON_INSTALL";
        };
        category = "Developer Tools";
      }
    ];
  };
  # programs.codex.plugins は crit なども書き込む ~/.agents/plugins/marketplace.json を
  # symlink で上書きするため、独自マーケットプレイスとして config.toml 経由で登録する
  marketplace = pkgs.runCommandLocal "codex-dotfiles-marketplace" { } ''
    mkdir -p $out/.agents/plugins $out/plugins
    cp -r ${gitAttribution} $out/plugins/git-attribution
    chmod -R u+w $out/plugins
    mkdir -p $out/plugins/git-attribution/.codex-plugin
    cp ${builtins.toFile "plugin.json" gitAttributionManifest} $out/plugins/git-attribution/.codex-plugin/plugin.json
    cp ${builtins.toFile "marketplace.json" marketplaceManifest} $out/.agents/plugins/marketplace.json
  '';
in
{
  # openai/codex#32658 修正後は programs.codex.rules へ移す
  home.activation.codexRules = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -Dm644 ${./home-manager.rules} "$HOME/.codex/rules/home-manager.rules"
  '';

  programs.codex = {
    enable = true;
    package = null;
    mutableSettings = true;
    marketplaces.dotfiles = marketplace;

    settings = {
      plugins."git-attribution@dotfiles".enabled = true;

      personality = "friendly";
      developer_instructions = ''
        When you create a git commit, always append this trailer to the commit message exactly once:

        Co-authored-by: Codex <noreply@openai.com>

        Do not add it when only proposing a commit. Add it only to commits you actually create.'';
      web_search = "live";
      approvals_reviewer = "auto_review";
      service_tier = "default";

      features = {
        default_mode_request_user_input = true;
        prevent_idle_sleep = true;
        network_proxy = true;
        plugin_hooks = true;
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
