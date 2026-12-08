{ lib, pkgs, ... }:
{
  programs.zsh = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    autosuggestion.enable = true;
    historySubstringSearch.enable = true;
    syntaxHighlighting = {
      enable = true;
      highlighters = [ "regexp" ];
    };

    zsh-abbr = {
      enable = true;
      abbreviations = {
        "..." = "cd ../..";
        ".." = "cd ..";
        dc = "docker compose";
        ff = "fastfetch";
        l = "ls -l";
        la = "ls -a";
        lg = "lazygit";
        ll = "ls -l";
        lla = "ls -la";
        nv = "nvim";
      };
    };

    plugins = [
      {
        name = "zsh-autopair";
        src = pkgs.zsh-autopair;
        file = "share/zsh/zsh-autopair/autopair.zsh";
      }
      {
        name = "zsh-z";
        src = pkgs.zsh-z;
        file = "share/zsh-z/zsh-z.plugin.zsh";
      }
      # 補完関数だけを fpath に足す。読み込むスクリプトは無い
      {
        name = "zsh-completions";
        src = pkgs.zsh-completions;
      }
    ];

    shellAliases = {
      ls = "LC_COLLATE=C ls --color=auto --human-readable --group-directories-first -F";
      grep = "grep --color=auto";
      dc = "docker compose";
      update = "brew update;brew upgrade;brew cleanup";
    };

    initContent = lib.mkMerge [
      (builtins.readFile ./init.zsh)
      # ZSH_HIGHLIGHT_REGEXP は zsh-syntax-highlighting（1200）を読み込んだ後でないと代入できない
      (lib.mkOrder 1210 (builtins.readFile ./abbr-highlight.zsh))
    ];
  };
}
