{
  config,
  lib,
  pkgs,
  ...
}:
# Threadbear の Spotify パネル（ウィンドウ下端に置いてフッター代わりにしている）。
# Spotify デスクトップアプリを AppleScript で読むので macOS だけ
lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
  # ~/.threadbear/patches は Threadbear が常に信頼する置き場所。
  # runner はパッチを mtime で読み直すので、mtime が固定の Nix store へのリンク（home.file）ではなく実ファイルをコピーする。
  # モジュールを外してもこのファイルは残るので、その時は手で消す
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
