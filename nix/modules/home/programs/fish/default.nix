{ pkgs, ... }:
{
  programs.fish = {
    enable = true;
    shellAbbrs = {
      dc = "docker compose";
      lg = "lazygit";
    };
    plugins = [
      {
        name = "z";
        inherit (pkgs.fishPlugins.z) src;
      }
    ];
  };

  xdg.configFile = {
    "fish/conf.d" = {
      source = ./conf.d;
      recursive = true;
    };
    "fish/functions" = {
      source = ./functions;
      recursive = true;
    };
  };
}
