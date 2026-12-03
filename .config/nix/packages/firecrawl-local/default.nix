# crates.io の公開版をビルドする（`cargo install firecrawl-local` と同じソース・同じ Cargo.lock）。
# 更新は `just update-packages`（`just up` からも呼ばれる）。手で書き換えない。
{
  lib,
  rustPlatform,
  fetchCrate,
  pkg-config,
  aws-lc,
  zstd,
}:
rustPlatform.buildRustPackage rec {
  pname = "firecrawl-local";
  version = "0.1.1";

  src = fetchCrate {
    inherit pname version;
    hash = "sha256-XJFUTjVZjZ0FT3YD9ZZNtTqkLLlFwB3+H4ANkHZxVXQ=";
  };

  cargoHash = "sha256-aX5ratj+E3t2lG0iHTzjjlGl/FgA+4vFuHWabLPYXdI=";

  # nixpkgs は aws-lc-sys にシステムの AWS-LC・zstd を使わせる設定なので、それを渡す
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    aws-lc
    zstd
  ];

  # テストはネットワークとブラウザを使うため、ビルド時には走らせない
  doCheck = false;

  meta = {
    description = "Firecrawl scrape, crawl and map API on your own machine from one binary";
    homepage = "https://github.com/firecrawl/firecrawl/tree/main/apps/local";
    license = lib.licenses.agpl3Only;
    mainProgram = "firecrawl-local";
    # quokka でしかビルドを確かめていない。darwin で使うなら確かめてから広げる
    platforms = lib.platforms.linux;
  };
}
