{
  lib,
  rustPlatform,
  fetchCrate,
  pkg-config,
  aws-lc,
  zstd,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "firecrawl-local";
  version = "0.1.1";

  src = fetchCrate {
    inherit (finalAttrs) pname version;
    hash = "sha256-XJFUTjVZjZ0FT3YD9ZZNtTqkLLlFwB3+H4ANkHZxVXQ=";
  };

  cargoHash = "sha256-aX5ratj+E3t2lG0iHTzjjlGl/FgA+4vFuHWabLPYXdI=";

  # nixpkgs は aws-lc-sys にシステムの AWS-LC・zstd を使わせる設定なので、それを渡す
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    aws-lc
    zstd
  ];

  doCheck = false;

  meta = {
    description = "Firecrawl scrape, crawl and map API on your own machine from one binary";
    homepage = "https://github.com/firecrawl/firecrawl/tree/main/apps/local";
    license = lib.licenses.agpl3Only;
    mainProgram = "firecrawl-local";
    platforms = lib.platforms.linux;
  };
})
