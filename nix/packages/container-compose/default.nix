# Apple container の `container compose` プラグイン（Orchard の Compose タブと同じ planner）。
# GitHub Releases のビルド済み tarball をそのまま使う。プラグインのディレクトリは
# libexec/container-plugins/compose に置くので、CONTAINER_INSTALL_ROOT をこのパッケージを含む
# prefix に向けた container から見える（mac プロファイルの home.nix で container と合成している）。
# 更新は `just update-packages`（`just up` からも呼ばれる）。手で書き換えない。
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "container-compose";
  version = "0.9.0";

  src = fetchurl {
    url = "https://github.com/andrew-waters/compose/releases/download/${finalAttrs.version}/compose-${finalAttrs.version}-macos-arm64.tar.gz";
    hash = "sha256-4XY2JdIerdNNzAdT48EvNTTOYYJrsYDo+3Tbu6iw/Y0=";
  };

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/container-plugins"
    cp -R . "$out/libexec/container-plugins/compose"
    runHook postInstall
  '';

  # strip するとバイナリの ad-hoc 署名が壊れ、Apple Silicon では起動できなくなる
  dontFixup = true;

  meta = {
    description = "container compose plugin for Apple's container CLI";
    homepage = "https://compose.andon.dev";
    changelog = "https://github.com/andrew-waters/compose/releases/tag/${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "aarch64-darwin" ];
  };
})
