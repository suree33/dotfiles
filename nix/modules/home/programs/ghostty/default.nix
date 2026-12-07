{ pkgs, ... }:
{
  programs.ghostty = {
    enable = true;
    package = pkgs.ghostty-bin;
    settings = {
      auto-update = "off";

      font-family = [
        "0xProto Nerd Font"
        "UDEV Gothic NF"
      ];

      theme = "light:Catppuccin Latte,dark:Catppuccin Mocha";

      quick-terminal-position = "center";
      quick-terminal-size = "1700px,50%";
      quick-terminal-screen = "macos-menu-bar";
      quick-terminal-animation-duration = 0;

      keybind = [
        "cmd+ctrl+`=toggle_quick_terminal"
        "global:cmd+ctrl+`=toggle_quick_terminal"
        "global:opt+enter=new_window"
      ];

      background-opacity = "1.00";
      background-blur = true;
    };
  };
}
