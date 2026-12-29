{ lib, buildNpmPackage, nodejs_24, fetchzip }:
let
  translators = fetchzip {
    url = "https://codeload.github.com/zotero/translators/tar.gz/7c0e26330ccc7cbdbc26df09f66a3067a0b17f84";
    extension = "tar.gz";
    hash = "sha256-dqVRfQDB6KWoNRDsbqYFA5wkeTMMvQB2uUGH5syKIdY=";
  };
in
buildNpmPackage {
  pname = "zotero-translation-server";
  version = "2.0.5";

  nodejs = nodejs_24;

  src = builtins.fetchGit {
    url = "https://github.com/zotero/translation-server.git";
    rev = "3a9d17614896fc1fea73d7b880ea79273b605275";
    submodules = true;
  };

  npmDepsHash = "sha256-yFL4n3DduhVizxnjbEA8kupR35wODJMDtodGOmqH9L4=";

  makeCacheWritable = true;
  dontNpmBuild = true;

  npmFlags = [
    "--omit=dev"
    "--ignore-scripts"
  ];

  installPhase = ''
    runHook preInstall

    app="$out/lib/translation-server"
    mkdir -p "$app" "$out/bin"

    cp -r config src node_modules package.json "$app/"

    mkdir "$app/modules"
    cp -r modules/{translate,utilities,zotero-schema} "$app/modules/"

    ln -s ${translators} "$app/modules/translators"

    makeWrapper ${nodejs_24}/bin/node "$out/bin/translation-server" \
      --set NODE_CONFIG_DIR "$app/config" \
      --add-flags "$app/src/server.js"

    runHook postInstall
  '';

  meta = {
    mainProgram = "translation-server";
    license = lib.licenses.agpl3Only;
  };
}
