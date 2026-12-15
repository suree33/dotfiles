{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  nushell,
}:
let
  # Sparkle は同じバージョンでもビルド番号が変われば更新する。
  version = "1.0.1";
  rev = "11";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "paco";
  version = "${version}-${rev}";

  src = fetchurl {
    url = "https://paco-assets.kiok.jp/releases/Paco-${finalAttrs.version}.dmg";
    hash = "sha256-ZZ1+m+ppMnkaYjvgUsJ6rQWwDF/SSAdhnXH90APSfY4=";
  };

  nativeBuildInputs = [ _7zz ];
  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications"
    cp -R Paco.app "$out/Applications/"
    runHook postInstall
  '';

  # 署名済みのアプリを strip すると署名が壊れる。
  dontFixup = true;

  passthru.updateScript = [
    (lib.getExe nushell)
    "--no-config-file"
    ./update.nu
    rev
  ];

  meta = {
    description = "Clipboard manager for macOS";
    homepage = "https://paco.tools/";
    changelog = "https://paco.tools/ja/changelog";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "aarch64-darwin" ];
  };
})
