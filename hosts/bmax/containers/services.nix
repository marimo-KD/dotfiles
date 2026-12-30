{ lib }:
let
  # Keep the address stable when unrelated services are added or removed.
  autoId = name:
    1 + lib.mod (lib.fromHexString (builtins.substring 0 4 (builtins.hashString "sha256" name))) 254;

  services = rec {
    forgejo = {
      sshPort = 2222;
      sshHost = "forgejo.internal";
      domain = "forgejo";
      mirrorSSH = true;
      port = 3000;
      internet = false;
      allow = [ ];
    };
    silverbullet = {
      port = 3000;
      domain = "sb";
      internet = false;
      allow = [ ];
    };
    t3 = {
      port = 3773;
      domain = "t3";
      allowHttps = [ "silverbullet" ];
      internet = true;
      allow = [ { service = "forgejo"; port = forgejo.sshPort; } ];
    };
    zotero = {
      domain = "zt";
      port = 1969;
      internet = true;
      allow = [ ];
    };
  };
in
lib.mapAttrs (name: svc:
  let
    id = svc.id or (autoId name);
  in
  svc // {
    inherit id;
    allowHttps = svc.allowHttps or [ ];
    interface = "ve-${name}";
    hostAddress = "10.100.${toString id}.1";
    localAddress = "10.100.${toString id}.2";
  }
) services

