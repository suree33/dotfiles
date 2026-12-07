{ pkgs, config, ... }:
{
  environment.shells = [ pkgs.fish ];
  programs.fish.enable = true;
  users.users.${config.system.primaryUser}.shell = pkgs.fish;
}
