{ config, pkgs, ... }:
let
  homeDir = config.home.homeDirectory;
  rcloneDropboxPrepare = pkgs.writeShellScript "rclone-dropbox-prepare" ''
    set -eu

    # 前回の FUSE マウントが stale（Transport endpoint is not connected）のまま残っていると
    # install -d や非空チェックが失敗して再起動ループになるため、先に lazy unmount する。
    # nix store の fusermount3 は setuid ではないため EPERM で外せない。system の setuid
    # ヘルパー（Ubuntu: /usr/bin/fusermount3）を優先し、無ければ nix 版も試す。失敗しても続行する。
    for f in /usr/bin/fusermount3 /usr/bin/fusermount /run/wrappers/bin/fusermount3 \
      ${pkgs.fuse3}/bin/fusermount3; do
      [ -x "$f" ] || continue
      if "$f" -uz ${homeDir}/mnt/dropbox 2>/dev/null; then
        break
      fi
    done

    ${pkgs.coreutils}/bin/install -d -m 0700 \
      ${homeDir}/mnt/dropbox \
      ${homeDir}/.cache/rclone/dropbox-vfs

    if [ -n "$(${pkgs.findutils}/bin/find ${homeDir}/mnt/dropbox -mindepth 1 -maxdepth 1 -print -quit)" ]; then
      echo "Refusing to mount Dropbox over a non-empty directory" >&2
      exit 1
    fi
  '';
in
{
  systemd.user.services.rclone-dropbox = {
    Unit = {
      Description = "Mount Dropbox with rclone";
      Wants = [ "network-online.target" ];
      After = [ "network-online.target" ];
    };

    Service = {
      Type = "simple";
      ExecStartPre = rcloneDropboxPrepare;
      ExecStart = "${pkgs.rclone}/bin/rclone mount dropbox: %h/mnt/dropbox --config %h/.config/rclone/rclone.conf --vfs-cache-mode writes --cache-dir %h/.cache/rclone/dropbox-vfs --vfs-cache-max-size 10Gi --vfs-cache-max-age 12h --vfs-cache-min-free-space 50Gi --vfs-cache-poll-interval 1m --vfs-write-back 5s --dir-cache-time 5m --poll-interval 1m --buffer-size 8Mi --umask 077";
      Restart = "on-failure";
      RestartSec = "30s";
      SuccessExitStatus = 143;
      TimeoutStopSec = "30s";
    };

    Install.WantedBy = [ "default.target" ];
  };
}
