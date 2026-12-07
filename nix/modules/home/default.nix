{
  pkgs,
  lib,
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
    ./programs/threadbear-spotify
  ];

  home = {
    stateVersion = "26.05";

    packages = with pkgs; [
      # dotfiles dev tools
      statix
      deadnix
      nixfmt
      just

      # chezmoi
      chezmoi

      # git
      gh
      ghq
      lazygit
      git-wt
      hunk

      # essentials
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

      # utilities
      btop
      fastfetch
      imagemagick
      fontforge
      ffmpeg
      yt-dlp
      obsidian

      # dev tools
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

      # fonts
      udev-gothic
      udev-gothic-nf

      # AI
      llmAgents.amp
      llmAgents.codex
      llmAgents.claude-code
      llmAgents.pi
      llmAgents.opencode2
      llmAgents.herdr
      llmAgents.herdr-core
      llmAgents.crit
      llmAgents.skills

      # 1Password
      _1password-cli
    ];

    file = {
      ".config/nix/nix.conf".text = ''
        extra-substituters = https://cache.numtide.com https://nix-community.cachix.org https://devenv.cachix.org https://nix-darwin.cachix.org
        extra-trusted-public-keys = niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g= nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs= devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw= nix-darwin.cachix.org-1:LxMyKzQk7Uqkc1Pfq5uhm9GSn07xkERpy+7cpwc006A=
      '';
    };

    sessionVariables = {
    };
  };

  # Hex の AI 書き直しは OpenCode の background server が必要だが、Hex は自分で起動しないため常駐させる
  launchd.agents.opencode-service = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [
        "${llmAgents.opencode2}/bin/opencode2"
        "service"
        "start"
      ];
      RunAtLoad = true;
      StartInterval = 600;
    };
  };

  programs = {
    home-manager.enable = true;

    git = {
      enable = true;
      settings = {
        user.name = lib.mkDefault "suree33";
        user.email = lib.mkDefault "d@sur33.com";
        credential = {
          "https://github.com".helper = [
            ""
            "!${pkgs.gh}/bin/gh auth git-credential"
          ];
          "https://gist.github.com".helper = [
            ""
            "!${pkgs.gh}/bin/gh auth git-credential"
          ];
        };

        core.pager = "hunk pager";

        init.defaultBranch = "main";

        merge.conflictStyle = "zdiff3";

        pull.rebase = true;
        push = {
          default = "current";
          autoSetupRemote = true;
        };

        alias = {
          sync = "!git pull && git push";
          co = "checkout";
          b = "branch";
          a = "add";
          cm = "commit -m";
          st = "status -s";
          lg = "log --oneline --decorate --all";
          unstage = "reset HEAD --";
          last = "log -1 HEAD";
          type = "cat-file -t";
          dump = "cat-file -p";
        };

        ghq.root = "~/Documents";
      };
    };
  };

  # colima は macOS 専用。Linux（quokka）はネイティブの docker.service を使うため有効化しない。
  services.colima = {
    enable = pkgs.stdenv.hostPlatform.isDarwin;
    # profiles を定義するとモジュール既定の default プロファイルが丸ごと置き換わるため、既定値も再指定する
    profiles.default = {
      isActive = true;
      isService = true;
      setDockerHost = true;
      # 既存の colima.yaml とファイル衝突しないようにマージする
      mutableSettings = true;
      settings = {
        cpu = 4;
        memory = 8;
        # rosetta は vmType = "vz" が必須
        vmType = "vz";
        rosetta = true;
      };
    };
  };
}
