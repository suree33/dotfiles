{
  lib,
  pkgs,
  llmAgents,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
in
{
  programs.herdr = {
    enable = true;
    package = llmAgents.herdr;
    settings = lib.mkIf isDarwin (lib.importTOML ./config.toml);
  };

  xdg.configFile."herdr/now-playing.sh" = lib.mkIf isDarwin { source = ./now-playing.sh; };
}
