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
    settings.aliases = {
      co = "pr checkout";
    };
    extensions = [
      pkgs.gh-actions-lock
      pkgs.gh-poi
      inputs.gh-pr-todo.packages.${system}.default
      pkgs.gh-stack
    ];
  };

  my.agentSkills."gh-stack" = {
    source = "${pkgs.gh-stack}/share/skills/gh-stack/gh-stack";
    validateAtBuild = true;
  };
}
