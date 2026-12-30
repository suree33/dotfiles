{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.quokka.backup;
  bundle = pkgs.runCommand "quokka-backup" { } ''
    mkdir -p "$out"
    substitute ${cfg.script} "$out/backup" \
      --replace-fail 'readonly RESTIC_BIN=/usr/bin/restic' 'readonly RESTIC_BIN=${pkgs.restic}/bin/restic' \
      --replace-fail 'readonly OP_BIN=/home/suree/.nix-profile/bin/op' 'readonly OP_BIN=${pkgs._1password-cli}/bin/op' \
      --replace-fail 'chown "$BACKUP_USER:$BACKUP_USER"' 'chown "$BACKUP_USER:$(id -gn "$BACKUP_USER")"' \
      --replace-fail 'PATH="$USER_HOME/.nix-profile/bin:' 'PATH="/run/current-system/sw/bin:/etc/profiles/per-user/suree/bin:'
    install -m755 ${cfg.dump} "$out/backup-dump.sh"
    install -m644 ${cfg.excludes} "$out/excludes.txt"
    install -m644 ${cfg.hddExcludes} "$out/excludes-hdd.txt"
    bash -n "$out/backup"
    bash -n "$out/backup-dump.sh"
  '';
  source =
    description:
    lib.mkOption {
      type = lib.types.path;
      inherit description;
    };
in
{
  options.quokka.backup = {
    enable = lib.mkEnableOption "the physical host backup after a restore test";
    script = source "Reviewed backup script without credentials.";
    dump = source "Database dump helper.";
    excludes = source "Shared exclusions.";
    hddExcludes = source "Disk-specific exclusions.";
  };
  config = lib.mkIf cfg.enable {
    systemd = {
      services = {
        restic-hdd-backup = {
          description = "Back up quokka to the external disk";
          after = [
            "local-fs.target"
            "mnt-restic.mount"
            "docker.service"
          ];
          onFailure = [ "restic-hdd-backup-failure.service" ];
          environment.RESTIC_HDD_LIBDIR = "${bundle}";
          path = with pkgs; [
            bash
            coreutils
            util-linux
            findutils
            gnugrep
            gnused
            gawk
            restic
            rsync
            python3
            docker
            nix
            systemd
            lvm2
            _1password-cli
          ];
          serviceConfig = {
            Type = "oneshot";
            CacheDirectory = "restic-hdd-backup";
            LoadCredentialEncrypted = "op-service-account-token:/etc/restic-hdd-backup/op-service-account-token.cred";
            ExecStartPre = "${pkgs.util-linux}/bin/mountpoint -q /mnt/restic";
            ExecStart = "${pkgs.bash}/bin/bash ${bundle}/backup";
            TimeoutStartSec = "12h";
            Nice = 19;
            IOSchedulingClass = "idle";
          };
        };
        restic-hdd-backup-failure = {
          serviceConfig.Type = "oneshot";
          script = ''
            ${pkgs.util-linux}/bin/logger -p user.err -t restic-hdd-backup "Backup failed. See journalctl -u restic-hdd-backup.service"
          '';
        };
      };

      timers.restic-hdd-backup = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-* 03:15:00";
          Persistent = true;
          RandomizedDelaySec = "20m";
        };
      };
    };
  };
}
