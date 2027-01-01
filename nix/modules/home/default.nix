{ pkgs, inputs, ... }:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ./agent-instructions.nix
    ./nix
    ./profile.nix
    ./programs/agent-skills
    ./programs/ask
    ./programs/claude-code
    ./programs/codex
    ./programs/cspell.nix
    ./programs/evlat.nix
    ./programs/fish
    ./programs/gh
    ./programs/ghostty.nix
    ./programs/git.nix
    ./programs/herdr
    ./programs/lazygit.nix
    ./programs/pi
    ./programs/starship
    ./programs/threadbear-spotify
    ./programs/zed
    ./programs/zsh
  ];

  _module.args = { inherit llmAgents; };

  home = {
    stateVersion = "26.05";

    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };
    sessionPath = [ "$HOME/.local/bin" ];
    shellAliases = {
      ccusage = "bunx ccusage@latest";
      difit = "fnm exec --using=24 npx difit@latest";
    };

    packages = with pkgs; [
      statix
      deadnix
      nixfmt
      just
      hk

      ghq
      git-wt
      hunk

      coreutils
      jq
      bc
      neovim
      bat
      ripgrep
      fzf
      tree
      watch
      zellij

      btop
      fastfetch
      imagemagick
      fontforge
      ffmpeg
      yt-dlp
      obsidian

      shellcheck
      shfmt
      actionlint
      act
      fnm
      nodejs_26
      bun
      pnpm
      typescript-language-server
      gopls
      pyright
      lua-language-server
      nil
      go
      golangci-lint
      rustup
      uv
      docker
      catppuccin-whiskers
      catppuccin-catwalk

      udev-gothic
      udev-gothic-nf

      llmAgents.amp
      llmAgents.codex
      llmAgents.claude-code
      llmAgents.opencode2
      llmAgents.herdr-core
      llmAgents.crit
      llmAgents.skills
      devin-cli

      _1password-cli
    ];
  };

  programs.home-manager.enable = true;
}
