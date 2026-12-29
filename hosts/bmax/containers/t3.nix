{ lib, inputs, pkgs, ... }:

let
  services = import ./services.nix { inherit lib; };
  inherit (services.t3) localAddress port;
  inherit (services) forgejo;
  home = "/var/lib/t3";
  tools = with pkgs; [
    t3code codex antigravity-cli git openssh ripgrep fd jq curl procps
  ];
in
{
  systemd.services."container@t3".serviceConfig = {
    MemoryMax = "6G";
    CPUQuota = "200%";
    TasksMax = 1024;
  };

  services.nginx.virtualHosts."t3.vpn.aegagropila.org".locations."/".extraConfig = ''
    proxy_read_timeout 3600s;
    proxy_send_timeout 3600s;
    proxy_buffering off;
    proxy_cookie_flags ~ secure httponly;
    access_log off;
  '';

  containers.t3 = {
    autoStart = true;
    privateUsers = "pick";

    config = { pkgs, ... }: {
      system.stateVersion = "26.05";

      networking.hosts."${forgejo.localAddress}" = [ forgejo.sshHost ];
      programs.ssh.extraConfig = ''
        Host ${forgejo.sshHost}
          User git
          Port ${toString forgejo.sshPort}
          IdentityFile ${home}/.ssh/forgejo
          IdentitiesOnly yes
      '';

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



