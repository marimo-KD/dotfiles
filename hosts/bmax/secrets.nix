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
      "cloudflare/dns-api-token" = {
        mode = "0400";
      };
    };
  };
}
