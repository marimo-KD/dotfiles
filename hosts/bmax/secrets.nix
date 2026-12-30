{ ... }:

{
  sops = {
    defaultSopsFile = ../../sops/bmax.yaml;

    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      generateKey = false;
      sshKeyPaths = [ ];
    };

    gnupg.sshKeyPaths = [ ];

    secrets = {
      "cloudflare/dns-api-token".mode = "0400";
      "backup/restic-password".mode = "0400";
      "t3/kudpc-key" = {
        mode = "0400";
        restartUnits = [ "container@t3.service" ];
      };
      "backup/rclone-conf".mode = "0400";
    };
  };
}
