{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  # flake.nix の nixConfig と同じ値を、flake 外の nix コマンド向けに nix.conf へ書く
  inherit ((import ../../../flake.nix)) nixConfig;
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
      ".config/nix/nix.conf".text = lib.concatStrings (
        lib.mapAttrsToList (name: value: "${name} = ${toString value}\n") nixConfig
      );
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
