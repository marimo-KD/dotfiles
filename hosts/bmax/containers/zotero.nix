{ lib, ... }:
let
  inherit ((import ./services.nix { inherit lib; }).zotero) localAddress port;
in
{
  containers.zotero = {
    autoStart = true;
    privateUsers = "pick";

    config = { pkgs, ... }:
      let
        server = pkgs.callPackage ../../../pkgs/zotero-translation-server.nix { };
      in
      {
        system.stateVersion = "26.11";

        systemd.services.zotero = {
          description = "Zotero Translation Server";
          wantedBy = [ "multi-user.target" ];
          after = [ "network.target" ];
          environment.NODE_CONFIG = builtins.toJSON {
            host = localAddress;
            inherit port;
          };
          serviceConfig = {
            ExecStart = lib.getExe server;
            DynamicUser = true;
            Restart = "on-failure";
            RestartSec = "5s";
          };
        };
      };
  };
}

