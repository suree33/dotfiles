{ pkgs, ... }:
{
  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = false;
    extensions = [
      pkgs.gh-actions-lock
      pkgs.gh-poi
      (pkgs.callPackage ./gh-pr-todo.nix { })
      pkgs.gh-stack
    ];
  };
}
