{ config, pkgs, ... }:

let
  home = "/var/lib/t3";
  firewall = pkgs.writeShellScript "t3-firewall" ''
    set -eu
    # Do not replace the old table while the VM still uses it.
    test ! -e /sys/class/net/vm-t3
    exec ${pkgs.nftables}/bin/nft -f ${./t3.nft}
  '';

  sandbox = {
    User = "t3";
    Group = "t3";
    StateDirectory = "t3";
    StateDirectoryMode = "0700";
    WorkingDirectory = home;
    UMask = "0077";
    ExecStartPre = [ "+${firewall}" ];

    ProtectSystem = "strict";
    ProtectHome = true;
    PrivateTmp = true;
    PrivateDevices = true;
    InaccessiblePaths = [
      "-/run/secrets" "-/run/secrets.d" "-/run/keys" "-/run/credentials"
      "-/run/user" "-/run/podman" "-/run/tailscale" "-/run/dbus" "-/run/nscd"
      "-/run/systemd/private" "-/run/varlink" "-/run/acme"
      "-/var/lib/acme" "-/var/lib/podman" "-/var/lib/tailscale"
      "-/var/lib/sops-nix" "-/var/lib/microvms"
    ];
    NoNewPrivileges = true;
    CapabilityBoundingSet = "";
    AmbientCapabilities = "";
    RestrictSUIDSGID = true;
    RestrictAddressFamilies = [ "AF_UNIX" "AF_INET" "AF_NETLINK" ];
    SocketBindDeny = "any";
    ProtectKernelTunables = true;
    ProtectKernelModules = true;
    ProtectKernelLogs = true;
    ProtectControlGroups = true;
    ProtectClock = true;
    ProtectHostname = true;
    ProtectProc = "invisible";
    LockPersonality = true;
    RestrictRealtime = true;
    MemoryMax = "6G";
    CPUQuota = "200%";
    TasksMax = 1024;
  };
in
{
  users.groups.t3 = { };
  users.users.t3 = {
    isSystemUser = true;
    group = "t3";
    inherit home;
    shell = "${pkgs.shadow}/bin/nologin";
  };

  # Manual smoke test. The future T3 server will use the same sandbox.
  systemd.services.t3-check = {
    description = "Check T3 service isolation and Nix daemon access";
    after = [ "network-online.target" "nix-daemon.socket" ];
    wants = [ "network-online.target" ];
    requires = [ "nix-daemon.socket" ];
    environment = {
      HOME = home;
      NIX_REMOTE = "daemon";
    };
    path = [ config.nix.package pkgs.curl pkgs.netcat-openbsd ];
    serviceConfig = sandbox // {
      Type = "oneshot";
      TimeoutStartSec = "45s";
    };
    script = ''
      set -eu
      test "$(id -un)" = t3
      test -w "$HOME"
      test ! -w /etc
      test ! -x /home/marimo
      test ! -x /run/secrets
      test ! -x /var/lib/podman
      mkdir -p "$HOME/projects"
      nix-store --check-validity "$(readlink -f /run/current-system)"
      echo "t3: filesystem and Nix daemon OK"

      curl -q -4fsS --max-time 15 https://example.com/ -o /dev/null
      echo "t3: DNS and HTTPS OK"
      for addr in 127.0.0.1:13000 192.168.0.1:80 100.106.235.8:443; do
        if nc -4 -n -z -w 3 "''${addr%:*}" "''${addr##*:}"; then
          echo "t3: unexpected TCP connection to $addr" >&2
          exit 1
        fi
      done
      echo "t3: verify non_public reject counter >= 3"
    '';
  };
}

