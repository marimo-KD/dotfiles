{ lib, ... }:
let
  inherit ((import ./services.nix { inherit lib; }).silverbullet) port;
in
{
  containers.silverbullet = {
    autoStart = true;
    privateUsers = "pick";

    config = { pkgs, ... }: {
      system.stateVersion = "26.11";

      services.silverbullet = {
        enable = true;
        package = pkgs.callPackage ../../../pkgs/silverbullet.nix { };
        listenAddress = "0.0.0.0"; # allow chromium to access localhost
        listenPort = port;
        spaceDir = "/var/lib/silverbullet";
      };

      systemd.tmpfiles.rules = [
        "d /var/lib/silverbullet 0700 silverbullet silverbullet -"
        "L /data - - - - /var/lib/silverbullet"
      ];

      systemd.services.silverbullet = {
        # Never expose a fresh setup wizard before the old data is restored.
        unitConfig.ConditionPathExists = [
          "/var/lib/silverbullet/spaces.json"
          "/var/lib/silverbullet/users.json"
        ];
        environment = {
          CHROMIUM_PATH = "${pkgs.chromium}/bin/chromium";
          HOME = "/var/lib/silverbullet";
        };
        path = [ pkgs.git pkgs.openssh pkgs.curl pkgs.bash ];
        serviceConfig = {
          StateDirectoryMode = "0700";
          UMask = "0077";
          PrivateTmp = true;
        };
      };
    };
  };
}

