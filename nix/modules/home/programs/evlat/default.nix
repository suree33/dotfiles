{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  evlat = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.evlat;

  # Evlat は自分が書いたフックをコマンド文字列の完全一致で見分けるので、Evlat 0.2.4 が書く内容と同じ文字列にする
  socket = ''--unix-socket "$HOME/.config/evlat/run/evlat.sock"'';
  api = "http://127.0.0.1:48151";
  hookCommand =
    route:
    ''curl -q -s -m 2 --noproxy '*' ${socket} -X POST -H 'Content-Type: application/json' -H "X-Evlat-Task: ''${EVLAT_TASK:-}" -H "X-Evlat-Pid: $PPID" --data-binary @- ${api}${route} >/dev/null 2>&1 || true'';
  hookGroup = route: {
    hooks = [
      {
        type = "command";
        command = hookCommand route;
        timeout = 5;
      }
    ];
  };
  hooksFor = route: events: lib.genAttrs events (_: [ (hookGroup route) ]);

  claudeApproval = {
    hooks = [
      {
        type = "command";
        command = "curl -q -sf --noproxy '*' ${socket} -m 600 -H 'Content-Type: application/json' --data-binary @- ${api}/approval 2>/dev/null || true";
        timeout = 600;
      }
    ];
  };

  # 元の statusLine を包み、入力を Evlat に送ってから元のコマンドへ渡す
  statusLineRelay =
    original:
    ''sh -c 'i=$(cat; printf x); i=''${i%x}; printf %s "$i" | curl -q -s -m 2 --noproxy "*" ${socket} -X POST -H "Content-Type: application/json" --data-binary @- ${api}/usage/claude >/dev/null 2>&1 & printf %s "$i" | sh -c "$1"' evlat-statusline ''
    + "'${original}'";
in
{
  options.my.evlat.enable = lib.mkEnableOption "Evlat と、Claude Code・Codex からのフック";

  config = lib.mkIf config.my.evlat.enable {
    home.packages = [ evlat ];

    # Evlat は Sparkle で自分を更新するが、copyApps が `dot switch` のたびに nix の版へ戻すため止める。
    targets.darwin.defaults."dev.kalaomer.evlat" = {
      SUEnableAutomaticChecks = false;
      SUAutomaticallyUpdate = false;
    };

    programs.claude-code.settings = {
      hooks =
        lib.recursiveUpdate
          (hooksFor "/hook" [
            "SessionStart"
            "SessionEnd"
            "UserPromptSubmit"
            "PreToolUse"
            "PostToolUse"
            "PostToolUseFailure"
            "PermissionRequest"
            "PermissionDenied"
            "Notification"
            "Stop"
            "StopFailure"
          ])
          {
            PermissionRequest = [
              (hookGroup "/hook")
              claudeApproval
            ];
          };
      # shortcut: claude-code モジュールの statusLine を写している。あちらを変えたらここも合わせる
      statusLine.command = lib.mkForce (statusLineRelay "bash ~/.claude/scripts/statusline-command.sh");
    };

    # hooks.json は herdr や rex も書き込むので、config.toml のインライン hooks に置く
    programs.codex.settings.hooks = hooksFor "/hook/codex" [
      "SessionStart"
      "SessionEnd"
      "UserPromptSubmit"
      "PreToolUse"
      "PostToolUse"
      "PermissionRequest"
      "Stop"
      "Interrupt"
    ];
  };
}
