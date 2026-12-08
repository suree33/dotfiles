{
  programs.lazygit = {
    enable = true;
    # lg は abbr で lazygit に展開している。同名のラッパー関数は作らせない
    enableFishIntegration = false;
    enableZshIntegration = false;
    settings.git.diffRenderers = [
      {
        colorArg = "always";
        command = "hunk pager --mode split --line-numbers";
      }
    ];
  };
}
