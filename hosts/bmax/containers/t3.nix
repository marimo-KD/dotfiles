{ config, lib, inputs, pkgs, ... }:

let
  hostAddress = "10.100.1.1";
  localAddress = "10.100.1.2";

  port = 3773;
  internalInterface = "ve-t3";
  externalInterface = "enp2s0";

  dns = builtins.filter
    (addr: !(lib.hasInfix ":" addr))
    config.networking.nameservers;

  home = "/var/lib/t3";
  tools = with pkgs; [
    t3code codex antigravity-cli git openssh ripgrep fd jq curl procps
  ];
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

  services.nginx.virtualHosts."t3.vpn.aegagropila.org" = {
    forceSSL = true;
    useACMEHost = "vpn.aegagropila.org";
    locations."/" = {
      proxyPass = "http://${localAddress}:${toString port}";
      proxyWebsockets = true;
      extraConfig = ''
        proxy_read_timeout 3600s;
        proxy_send_timeout 3600s;
        proxy_buffering off;
        proxy_cookie_flags ~ secure httponly;
        access_log off;
      '';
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
        firewall.interfaces.eth0.allowedTCPPorts = [ port ];
      };

      users.groups.t3 = { };

      users.users.t3 = {
        isSystemUser = true;
        group = "t3";
        inherit home;
        shell = "${pkgs.shadow}/bin/nologin";
      };

      nixpkgs.overlays = [
        (final: prev:
          let
            unstable = import inputs.nixpkgs-unstable {
              system = prev.stdenv.hostPlatform.system;
              config.allowUnfreePredicate = pkg: prev.lib.getName pkg == "antigravity-cli";
            };
          in {
            inherit (unstable) codex antigravity-cli;
            t3code = unstable.t3code.override {
              inherit (final) codex git;
              enableGitHub = false;
              browser = null;
            };
          })
      ];

      nix.settings.experimental-features = [ "nix-command" "flakes" ];
      environment.systemPackages = tools;

      environment.etc."t3code/policy.json".text = builtins.toJSON {
        schemaVersion = 1;
        organization = "Bmax";
        settings.defaultRuntimeMode = { value = "auto"; locked = false; };
        limits = {
          maxRuntimeMode = "auto";
          connect = false;
          telemetry = false;
          updates.mode = "off";
          providers = {
            allowedDrivers = [ "codex" "antigravity" ];
            instances.antigravity = {
              locked = true;
              binaryPath = "${pkgs.antigravity-cli}/bin/agy";
            };
            instances.codex = {
              locked = true;
              binaryPath = "${pkgs.codex}/bin/codex";
            };
          };
        };
      };

      systemd.services.t3-code = {
        description = "T3 Code server";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        path = tools ++ [ "/run/current-system/sw" ];
        environment = {
          HOME = home;
          SHELL = "${pkgs.bashInteractive}/bin/bash";
          NIX_REMOTE = "daemon";
        };
        preStart = "mkdir -p ${home}/projects";
        serviceConfig = {
          User = "t3";
          Group = "t3";
          StateDirectory = "t3";
          StateDirectoryMode = "0700";
          WorkingDirectory = home;
          UMask = "0077";
          NoNewPrivileges = true;
          ExecStart = "${pkgs.t3code}/bin/t3 serve --host ${localAddress} --port ${toString port}";
          # Keep the startup pairing code out of the journal.
          StandardOutput = "null";
          StandardError = "journal";
          Restart = "on-failure";
          RestartSec = "5s";
        };
      };

    };
  };
}


