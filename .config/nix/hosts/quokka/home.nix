{ pkgs, inputs, ... }:

let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  # 自作パッケージ（.config/nix/packages、flake.nix の perSystem で公開）
  localPkgs = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
  rcloneDropboxPrepare = pkgs.writeShellScript "rclone-dropbox-prepare" ''
    set -eu

    # 前回の FUSE マウントが stale（Transport endpoint is not connected）のまま残っていると
    # install -d や非空チェックが失敗して再起動ループになるため、先に lazy unmount する。
    # nix store の fusermount3 は setuid ではないため EPERM で外せない。system の setuid
    # ヘルパー（Ubuntu: /usr/bin/fusermount3）を優先し、無ければ nix 版も試す。失敗しても続行する。
    for f in /usr/bin/fusermount3 /usr/bin/fusermount /run/wrappers/bin/fusermount3 \
      ${pkgs.fuse3}/bin/fusermount3; do
      [ -x "$f" ] || continue
      if "$f" -uz /home/suree/mnt/dropbox 2>/dev/null; then
        break
      fi
    done

    ${pkgs.coreutils}/bin/install -d -m 0700 \
      /home/suree/mnt/dropbox \
      /home/suree/.cache/rclone/dropbox-vfs

    if [ -n "$(${pkgs.findutils}/bin/find /home/suree/mnt/dropbox -mindepth 1 -maxdepth 1 -print -quit)" ]; then
      echo "Refusing to mount Dropbox over a non-empty directory" >&2
      exit 1
    fi
  '';
in
{
  home = {
    username = "suree";
    homeDirectory = "/home/suree";

    packages = with pkgs; [
      wrangler
      himalaya
      gws
      rclone
      cloudflared
      cf # Cloudflare公式CLI
      localPkgs.firecrawl-local

      # AI
      llmAgents.dsh
    ];
  };

  programs._1password-shell-plugins = {
    enable = true;
    plugins = with pkgs; [
      gh
    ];
  };

  systemd.user.services = {
    # Hermes の web_extract 用。全プロファイルが FIRECRAWL_API_URL=http://localhost:3002 を使う。
    # 認証なしの API なので loopback のみで待ち受ける。
    # FIRECRAWL_CLOUD=auto（2026-11-17 に決定）: 手元で取れなかったページだけ Firecrawl cloud で取り直す。
    # API キー（2026-11-22 に追加）は Nix store や git に入れないよう、手元の EnvironmentFile から読む。
    # ~/.hermes/.env には入れない。ファイルが無いホストではキーなし枠で動く（先頭の "-"）。
    firecrawl-local = {
      Unit = {
        Description = "Firecrawl Local API for Hermes web_extract";
        Wants = [ "network-online.target" ];
        After = [ "network-online.target" ];
      };

      Service = {
        Type = "simple";
        ExecStart = "${localPkgs.firecrawl-local}/bin/firecrawl-local serve --host 127.0.0.1 --port 3002";
        EnvironmentFile = "-%h/.config/firecrawl-cloud/firecrawl-local.env";
        Environment = [
          "FIRECRAWL_CLOUD=auto"
          "FIRECRAWL_CHROME_PATH=/usr/bin/google-chrome"
        ];
        Restart = "on-failure";
        RestartSec = "10s";
      };

      Install.WantedBy = [ "default.target" ];
    };

    # den: quokka-services の den/（自作ページと、操作の中継サーバー）。
    # loopback のみで待ち受け、tailnet へは `tailscale serve --https=9140`、外へは
    # Cloudflare Tunnel quokka-hermes + Access で den.sur33.com として出す。
    # 署名鍵などの秘密は git に入れず、手元の EnvironmentFile から読む。
    den = {
      Unit = {
        Description = "den: personal pages and action relay (tailnet + den.sur33.com)";
        After = [ "network-online.target" ];
      };

      Service = {
        Type = "simple";
        WorkingDirectory = "%h/services/den";
        ExecStart = "${pkgs.bun}/bin/bun server.ts";
        EnvironmentFile = "%h/.config/den/env";
        Environment = [ "PORT=3140" ];
        # 巻き添えの pkill が飛ばした SIGTERM で止まったままになったので、正常終了でも必ず起こす。
        Restart = "always";
        RestartSec = "5s";
      };

      Install.WantedBy = [ "default.target" ];
    };

    rclone-dropbox = {
      Unit = {
        Description = "Mount Dropbox with rclone";
        Wants = [ "network-online.target" ];
        After = [ "network-online.target" ];
      };

      Service = {
        Type = "simple";
        ExecStartPre = rcloneDropboxPrepare;
        ExecStart = "${pkgs.rclone}/bin/rclone mount dropbox: /home/suree/mnt/dropbox --config /home/suree/.config/rclone/rclone.conf --vfs-cache-mode writes --cache-dir /home/suree/.cache/rclone/dropbox-vfs --vfs-cache-max-size 10Gi --vfs-cache-max-age 12h --vfs-cache-min-free-space 50Gi --vfs-cache-poll-interval 1m --vfs-write-back 5s --dir-cache-time 5m --poll-interval 1m --buffer-size 8Mi --umask 077";
        Restart = "on-failure";
        RestartSec = "30s";
        SuccessExitStatus = 143;
        TimeoutStopSec = "30s";
      };

      Install.WantedBy = [ "default.target" ];
    };
  };

  imports = [
    ../../home-manager/home.nix
    inputs."op-shell-plugins".hmModules.default
  ];
}
