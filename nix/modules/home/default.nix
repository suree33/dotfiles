{
  pkgs,
  inputs,
  ...
}:
let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ./programs/agent-skills
    ./programs/codex
    ./programs/cspell
    ./programs/git
    ./programs/threadbear-spotify
    inputs.op-shell-plugins.hmModules.default
  ];

  home = {
    stateVersion = "26.05";

    packages = with pkgs; [
      statix
      deadnix
      nixfmt
      just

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

    file = {
      ".config/nix/nix.conf".text = ''
        extra-substituters = https://cache.numtide.com https://nix-community.cachix.org https://devenv.cachix.org https://nix-darwin.cachix.org
        extra-trusted-public-keys = niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g= nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs= devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw= nix-darwin.cachix.org-1:LxMyKzQk7Uqkc1Pfq5uhm9GSn07xkERpy+7cpwc006A=
      '';
    };
  };

  programs = {
    home-manager.enable = true;

    _1password-shell-plugins = {
      enable = true;
      plugins = with pkgs; [ gh ];
    };
  };
}
