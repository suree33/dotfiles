{ pkgs, inputs, ... }:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ./nix
    ./programs/agent-skills
    ./programs/claude-code
    ./programs/codex
    ./programs/cspell.nix
    ./programs/evlat.nix
    ./programs/ghostty.nix
    ./programs/git.nix
    ./programs/onepassword.nix
    ./programs/threadbear-spotify
  ];

  home = {
    stateVersion = "26.05";

    packages = with pkgs; [
      statix
      deadnix
      nixfmt
      just
      doesNotExistSeed

      chezmoi

      gh
      ghq
      lazygit
      git-wt
      hunk

      fish
      coreutils
      neovim
      bat
      sheldon
      starship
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
      llmAgents.pi
      llmAgents.opencode2
      llmAgents.herdr
      llmAgents.herdr-core
      llmAgents.crit
      llmAgents.skills

      _1password-cli
    ];
  };

  programs.home-manager.enable = true;
}
