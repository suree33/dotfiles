{
  pkgs,
  inputs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) system;
in
{
  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = false;
    extensions = [
      pkgs.gh-actions-lock
      pkgs.gh-poi
      inputs.gh-pr-todo.packages.${system}.default
      pkgs.gh-stack
    ];
  };
}
