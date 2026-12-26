{ pkgs, ... }:
{
  users.users.suree.linger = true;
  programs.fuse.enable = true;

  # Hermes と uv がホーム以下に置く Python やネイティブ拡張を動かす。
  programs.nix-ld = {
    enable = true;
    libraries = [ pkgs.libopus ];
  };

  fonts.enableDefaultPackages = true;
  environment.systemPackages = with pkgs; [
    python3
    sqlite
    restic

    google-chrome
    xvfb
    xvfb-run
    xauth
    xdotool
    x11vnc
    tigervnc
    novnc
    python3Packages.websockify
  ];
  environment.pathsToLink = [ "/share/webapps/novnc" ];

  # 引き継ぐ user unit とスクリプトが絶対パスで呼ぶものだけを提供する。
  systemd.tmpfiles.rules = [
    "L /bin/bash - - - - /run/current-system/sw/bin/bash"
    "L /bin/kill - - - - /run/current-system/sw/bin/kill"
    "L /usr/bin/bash - - - - /run/current-system/sw/bin/bash"
    "L /usr/bin/python3 - - - - /run/current-system/sw/bin/python3"
    "L /usr/bin/google-chrome - - - - /run/current-system/sw/bin/google-chrome"
  ];
}
