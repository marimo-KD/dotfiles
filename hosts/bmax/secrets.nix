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
      test = {
        mode = "0400";
      };
    };
  };
}
