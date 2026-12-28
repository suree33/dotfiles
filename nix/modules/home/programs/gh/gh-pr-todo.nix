{
  stdenvNoCC,
  fetchurl,
}:
let
  assets = {
    x86_64-linux = {
      name = "linux-amd64";
      hash = "sha256-JrgQmW/bm5tNZEI5f4ALo612r9FQro7PYizZr4Zozaw=";
    };
    aarch64-darwin = {
      name = "darwin-arm64";
      hash = "sha256-/KA43YFTKNKHlBX4hkoUPWEhpuB3nt3PTpmisxz4mHY=";
    };
  };
  asset = assets.${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "gh-pr-todo";
  version = "2.0.3";
  src = fetchurl {
    url = "https://github.com/Suree33/gh-pr-todo/releases/download/v${finalAttrs.version}/${asset.name}";
    inherit (asset) hash;
  };
  dontUnpack = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/gh-pr-todo"
    runHook postInstall
  '';
})
