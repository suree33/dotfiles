{ pkgs, inputs, ... }:
{
  imports = [ inputs.op-shell-plugins.hmModules.default ];

  programs._1password-shell-plugins = {
    # programs.fish と programs.zsh が有効だと gh が op 経由のラッパーになる。これまで素の gh で動いていたので止めておく
    enable = false;
    plugins = with pkgs; [ gh ];
  };
}
