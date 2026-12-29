{ lib, stdenvNoCC, fetchurl, unzip }:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "silverbullet";
  version = "3.0.1";
  src = fetchurl {
    url = "https://github.com/silverbulletmd/silverbullet/releases/download/${finalAttrs.version}/silverbullet-server-linux-x86_64.zip";
    hash = "sha256-2vRFU4PbuQF2wKvH1wCVsV3IjnHPQRzSnwvMVqfwjxQ=";
  };
  nativeBuildInputs = [ unzip ];
  dontUnpack = true;
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    unzip "$src" silverbullet
    install -Dm755 silverbullet "$out/bin/silverbullet"
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    "$out/bin/silverbullet" --version | grep -F "${finalAttrs.version}"
  '';
  meta = {
    mainProgram = "silverbullet";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})

