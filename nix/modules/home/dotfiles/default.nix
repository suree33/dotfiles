{ lib, pkgs, ... }:
{
  home.file = {
    ".config/fish" = {
      source = ./config/fish;
      recursive = true;
    };
    ".config/starship.toml".source = ./config/starship.toml;
    ".config/lazygit/config.yml".source = ./config/lazygit/config.yml;
    ".config/sheldon/plugins.toml".source = ./config/sheldon/plugins.toml;
    ".config/zed/snippets" = {
      source = ./config/zed/snippets;
      recursive = true;
    };
    ".pi/agent/AGENTS.md".source = ./pi/agent/AGENTS.md;
    ".pi/agent/APPEND_SYSTEM.md".source = ./pi/agent/APPEND_SYSTEM.md;
    ".pi/agent/extensions" = {
      source = ./pi/agent/extensions;
      recursive = true;
    };
    ".pi/agent/prompts" = {
      source = ./pi/agent/prompts;
      recursive = true;
    };
  }
  // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
    ".zshrc".source = ./zshrc;
    ".config/herdr/config.toml".source = ./config/herdr/config.toml;
    ".config/herdr/now-playing.sh".source = ./config/herdr/now-playing.sh;
  };

  home.activation.writableAppConfigs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -Dm600 ${./config/zed/settings.json} "$HOME/.config/zed/settings.json"
    run install -Dm644 ${./config/zed/keymap.json} "$HOME/.config/zed/keymap.json"
    run install -Dm600 ${./config/ask/config.json} "$HOME/.config/ask/config.json"
    run install -Dm600 ${./config/zsh-abbr/user-abbreviations} "$HOME/.config/zsh-abbr/user-abbreviations"

    # pi は起動時に lastChangelogVersion を書き込む。上書きすると変更履歴が毎回表示されるので引き継ぐ
    piSettings="$HOME/.pi/agent/settings.json"
    piChangelogVersion=$(${lib.getExe pkgs.jq} -r '.lastChangelogVersion // empty' "$piSettings" 2>/dev/null || true)
    piMerged=$(mktemp)
    ${lib.getExe pkgs.jq} --arg version "$piChangelogVersion" \
      'if $version == "" then . else .lastChangelogVersion = $version end' \
      ${./pi/agent/settings.json} > "$piMerged"
    run install -Dm644 "$piMerged" "$piSettings"
    rm -f "$piMerged"
  '';
}
