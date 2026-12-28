{
  config,
  ...
}:
{
  virtualisation.quadlet =
    let
      inherit (config.virtualisation.quadlet) networks volumes builds;
    in
    {
      volumes = {
        silverbullet-data.volumeConfig = {};
      };
      containers.silverbullet.containerConfig = {
        image = "ghcr.io/silverbulletmd/silverbullet:latest";
        autoUpdate = "registry";
        networks = [ "podman" ];
        publishPorts = [ "127.0.0.1:13001:3000" ];
        volumes = [
          "${volumes.silverbullet-data.ref}:/data"
        ];
      };
    };
}
