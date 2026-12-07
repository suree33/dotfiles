{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "evlat";
  version = "0.2.4";

  src = fetchurl {
    url = "https://github.com/evlat/evlat/releases/download/v${finalAttrs.version}/Evlat-${finalAttrs.version}.zip";
    hash = "sha256-UqS9mbEj6LRb6LEqPdXuqfh71x/7GWKDHzd9IjatU8Y=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications"
    cp -R Evlat.app "$out/Applications/"
    runHook postInstall
  '';

  # strip などで中身を書き換えると Developer ID 署名と公証が壊れ、Gatekeeper に止められる
  dontFixup = true;

  meta = {
    description = "Status strip docked to the edge of the screen that shows what AI coding sessions are doing";
    homepage = "https://github.com/evlat/evlat";
    changelog = "https://github.com/evlat/evlat/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.fsl11Asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.platforms.darwin;
  };
})
