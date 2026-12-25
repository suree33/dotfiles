{ pkgs, ... }:
{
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
          ExecStart = "${pkgs.bash}/bin/bash /usr/local/sbin/restic-hdd-backup";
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

    # Enable the timer in the private host configuration after a successful restore test.
    timers.restic-hdd-backup.timerConfig = {
      OnCalendar = "*-*-* 03:15:00";
      Persistent = true;
      RandomizedDelaySec = "20m";
    };
  };
}
