{
  config,
  ...
}:
{
  virtualisation.quadlet =
    let
      inherit (config.virtualisation.quadlet) builds;
      source = builtins.fetchGit {
        url = "https://github.com/zotero/translation-server.git";
        rev = "3a9d17614896fc1fea73d7b880ea79273b605275";
        submodules = true;
      };
    in
    {
      builds.zotero-translator.buildConfig = {
        file = "${source}/Dockerfile";
        workdir = source.outPath;
      };
      containers.zotero-translator.containerConfig = {
        image = builds.zotero-translator.ref;
        networks = [ "podman" ];
        publishPorts = [ "127.0.0.1:13002:1969" ];
      };
    };
}
