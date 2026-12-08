{ lib, ... }:
{
  programs.zed-editor = {
    enable = true;
    # Zed 本体は Nix で入れていない
    package = null;
    userSettings = lib.importJSON ./settings.json;
    userKeymaps = lib.importJSON ./keymap.json;
  };

  xdg.configFile."zed/snippets" = {
    source = ./snippets;
    recursive = true;
  };
}
