{ config, lib, pkgs, ... }:
let
  # Enable after verifying the first manual restore.
  scheduled = false;
  state = "/var/lib/bmax-backup";
  stage = "${state}/snapshot";
  remote = "${state}/rclone.conf";
  seed = config.sops.secrets."backup/rclone-conf".path;
  marker = "/run/restic-backups-bmax";
  apps = [ "silverbullet" "forgejo" ];

  resume = pkgs.writeShellScript "resume-backup-service" ''
    set -eu
    if test -f "${marker}/$1"; then
      systemctl -M "$1" start "$1.service"
      systemctl -M "$1" is-active --quiet "$1.service"
      rm -f "${marker}/$1"
    fi
  '';
in
{
  # rclone needs a writable config for token refresh. Seed it only once.
  systemd.services.bmax-rclone = {
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "bmax-backup";
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
    script = ''
      if ! test -e ${remote}; then
        install -m 0600 ${seed} ${remote}.new
        mv ${remote}.new ${remote}
      fi
    '';
  };

  services.restic.backups.bmax = {
    repository = "rclone:gdrive:bmax-restic";
    passwordFile = config.sops.secrets."backup/restic-password".path;
    rcloneConfigFile = remote;
    createWrapper = true;
    initialize = false;
    paths = [ stage ];
    timerConfig = if scheduled then {
      OnCalendar = "*-*-* 03:15:00";
      RandomizedDelaySec = "10m";
      Persistent = true;
    } else null;
    pruneOpts = lib.optionals scheduled [
      "--keep-daily 14" "--keep-weekly 8" "--keep-monthly 12"
    ];
    runCheck = true;

    backupPrepareCommand = ''
      #!${pkgs.bash}/bin/bash
      set -euo pipefail
      # Check remote access and the source paths before any downtime.
      ${pkgs.restic}/bin/restic snapshots --latest 1 >/dev/null
      root=/var/lib/nixos-containers
      test -s "$root/silverbullet/var/lib/silverbullet/spaces.json"
      test -s "$root/silverbullet/var/lib/silverbullet/users.json"
      test -s "$root/forgejo/var/lib/forgejo/data/forgejo.db"
      test -d "$root/forgejo/var/lib/forgejo/repositories"
      test -s "$root/forgejo/var/lib/forgejo/custom/conf/secret_key"
      rm -rf -- ${stage}
      install -d -m 0700 ${stage}
      for app in ${lib.concatStringsSep " " apps}; do
        systemctl -M "$app" is-active --quiet "$app.service"
        touch "${marker}/$app"
        systemctl -M "$app" stop "$app.service"
        cp -a --one-file-system "$root/$app/var/lib/$app" "${stage}/$app"
        ${resume} "$app"
      done
    '';

    # ExecStopPost also runs when preparation or upload fails.
    backupCleanupCommand = ''
      #!${pkgs.bash}/bin/bash
      set -eu
      for app in ${lib.concatStringsSep " " apps}; do
        ${resume} "$app"
      done
      rm -rf -- ${stage}
    '';
  };

  systemd.services.restic-backups-bmax = {
    requires = [ "bmax-rclone.service" ];
    after = [ "bmax-rclone.service" ] ++ map (app: "container@${app}.service") apps;
    path = [ pkgs.rclone pkgs.systemd ];
    serviceConfig.UMask = "0077";
  };
}

