{ lib, ... }:
let
  inherit ((import ./services.nix { inherit lib; }).forgejo) port;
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
            DISABLE_SSH = true;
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

