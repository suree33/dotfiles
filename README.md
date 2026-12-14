# dotfiles

[![CI](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml)
[![CI: Nix build](https://github.com/suree33/dotfiles/actions/workflows/nix-build.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/nix-build.yaml)
[![Gitleaks](https://github.com/suree33/dotfiles/actions/workflows/gitleaks.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/gitleaks.yaml)

Nix（Home Manager、nix-darwin）で管理する個人用の dotfiles。

レビュー・調査用の `ask-agents` と日本語執筆用の `ja-writing` は、Nix を使わずに[プラグインとしてインストール](plugins/README.md)できる。

## セットアップ

Linux では次のコマンドで適用する。

```sh
git clone https://github.com/suree33/dotfiles.git ~/dotfiles
cd ~/dotfiles
nix develop -c just switch
hk install
```

macOS では `darwinModules.mac` を import する flake を別に用意し、`darwin-rebuild switch` で適用する。
