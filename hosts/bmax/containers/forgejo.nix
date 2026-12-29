{ lib, ... }:
let
  inherit ((import ./services.nix { inherit lib; }).forgejo) port sshHost sshPort;
  host = "forgejo.vpn.aegagropila.org";
in
{
  services.nginx.virtualHosts."${host}".locations."/".extraConfig = ''
    client_max_body_size 256m;
  '';
  containers.forgejo = {
    autoStart = true;
    privateUsers = "pick";

    config = { pkgs, config, ... }: {
      system.stateVersion = "26.11";

      networking.firewall.interfaces.eth0.allowedTCPPorts = [ sshPort ];

      systemd.services.forgejo.path = [ pkgs.openssh ];
      programs.ssh.knownHosts."github.com".publicKey =
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";

      services.forgejo = {
        enable = true;
        package = pkgs.forgejo-lts;
        database.type = "sqlite3";

        settings = {
          repository.FORCE_PRIVATE = true;
          server = {
            DOMAIN = host;
            ROOT_URL = "https://${host}/";
            HTTP_PORT = port;
            DISABLE_SSH = false;
            START_SSH_SERVER = true;
            BUILTIN_SSH_SERVER_USER = "git";
            SSH_DOMAIN = sshHost;
            SSH_PORT = sshPort;
            SSH_LISTEN_PORT = sshPort;
          };
          service = {
            DISABLE_REGISTRATION = true;
            REQUIRE_SIGNIN_VIEW = true;
          };
        };
      };

      # Make the same Forgejo CLI available for local administration.
      environment.systemPackages = [ config.services.forgejo.package pkgs.git ];
    };
  };
}

