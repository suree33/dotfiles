{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;
in
{
  programs.herdr = {
    enable = true;
    package = inputs.llm-agents.packages.${system}.herdr;
    settings = lib.mkIf isDarwin (lib.importTOML ./config.toml);
  };

  xdg.configFile."herdr/now-playing.sh" = lib.mkIf isDarwin { source = ./now-playing.sh; };
}
