{
  config,
  lib,
  pkgs,
  ...
}:
lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
  home.activation.threadbearSpotifyPatch = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    target="$HOME/.threadbear/patches/spotify.ts"
    if ! cmp -s ${./spotify.ts} "$target"; then
      run mkdir -p "$(dirname "$target")"
      run rm -f "$target"
      run install -m 644 ${./spotify.ts} "$target"
    fi
  '';

  launchd.agents.threadbear-spotify-player = {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.nodejs_26}/bin/node"
        "${./player}/server.mjs"
      ];
      RunAtLoad = true;
      KeepAlive = true;
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/threadbear-spotify-player.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/threadbear-spotify-player.log";
    };
  };
}
