{ config, lib, ... }:

let
  hostAddress = "10.100.1.1";
  localAddress = "10.100.1.2";

  internalInterface = "ve-t3";
  externalInterface = "enp2s0";

  dns = builtins.filter
    (addr: !(lib.hasInfix ":" addr))
    config.networking.nameservers;
in
{
  networking.nat = {
    enable = true;
    inherit externalInterface;
    internalInterfaces = [ internalInterface ];
  };

  networking.nftables.tables.t3 = {
    family = "inet";
    content = ''
      chain prerouting {
        type filter hook prerouting priority raw;

        iifname "${internalInterface}" meta nfproto != ipv4 drop
        iifname "${internalInterface}" ip saddr != ${localAddress} drop
      }

      chain input {
        type filter hook input priority -10;

        iifname "${internalInterface}" ct direction reply ct state established accept
        iifname "${internalInterface}" counter drop
      }

      chain forward {
        type filter hook forward priority -10;

        iifname "${internalInterface}" ip daddr {
          10.0.0.0/8,
          172.16.0.0/12,
          192.168.0.0/16,
          100.64.0.0/10,
          169.254.0.0/16
        } counter drop

        iifname "${internalInterface}" oifname "${externalInterface}" ct state { new, established } accept
        iifname "${internalInterface}" counter drop

        oifname "${internalInterface}" ct state { established, related } accept
        oifname "${internalInterface}" counter drop
      }
    '';
  };

  systemd.services."container@t3" = {
    requires = [ "nftables.service" ];
    after = [ "nftables.service" ];

    serviceConfig = {
      MemoryMax = "6G";
      CPUQuota = "200%";
      TasksMax = 1024;
    };
  };

  containers.t3 = {
    autoStart = true;
    privateUsers = "pick";
    privateNetwork = true;

    inherit hostAddress localAddress;

    config = { pkgs, ... }: {
      system.stateVersion = "26.05";

      networking = {
        useHostResolvConf = false;
        nameservers = dns;
        enableIPv6 = false;
      };

      users.groups.t3 = { };

      users.users.t3 = {
        isSystemUser = true;
        group = "t3";
        home = "/var/lib/t3";
        shell = "${pkgs.shadow}/bin/nologin";
      };

      systemd.services.t3-check = {
        description = "Test container localhost, Nix and outbound connectivity";
        environment = {
          HOME = "/var/lib/t3";
          NIX_REMOTE = "daemon";
        };
        serviceConfig = {
          Type = "oneshot";
          User = "t3";
          Group = "t3";
          StateDirectory = "t3";
          StateDirectoryMode = "0700";
          WorkingDirectory = "/var/lib/t3";
          UMask = "0077";
          NoNewPrivileges = true;
          TimeoutStartSec = "45s";
        };
        path = [ pkgs.curl pkgs.nix pkgs.python3 ];
        script = ''
          set -eu
          test "$(id -un)" = t3
          mkdir -p projects
          nix-store --check-validity "$(readlink -f /run/current-system)"
          echo "t3: Nix daemon OK"
          python3 - <<'PY'
          import socket
          with socket.socket() as server:
              server.bind(("127.0.0.1", 0))
              server.listen()
              with socket.create_connection(server.getsockname(), timeout=2):
                  print("t3: private localhost OK")
          PY
          curl -q -4fsS --max-time 15 https://example.com/ -o /dev/null
          echo "t3: DNS and HTTPS OK"
          python3 - <<'PY'
          import socket
          for target in [("${hostAddress}", 22), ("192.168.0.1", 80), ("100.100.100.100", 53)]:
              try:
                  with socket.create_connection(target, timeout=2):
                      raise SystemExit(f"unexpected connection to {target}")
              except (TimeoutError, ConnectionRefusedError):
                  pass
          print("t3: internal checks done, verify host drop counters")
          PY
        '';
      };
    };
  };
}


