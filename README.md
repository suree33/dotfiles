# dotfiles

[![CI](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/ci.yaml)
[![CI: Nix build](https://github.com/suree33/dotfiles/actions/workflows/nix-build.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/nix-build.yaml)
[![Gitleaks](https://github.com/suree33/dotfiles/actions/workflows/gitleaks.yaml/badge.svg?branch=main)](https://github.com/suree33/dotfiles/actions/workflows/gitleaks.yaml)

Nix（Home Manager、nix-darwin）と chezmoi で管理する個人用の dotfiles。

## セットアップ

Linux では次のコマンドで適用する。

```sh
git clone https://github.com/suree33/dotfiles.git ~/dotfiles
cd ~/dotfiles
nix develop -c just switch
chezmoi init --source ~/dotfiles/chezmoi
chezmoi apply
hk install
```

macOS では `darwinModules.mac` を import する flake を別に用意し、`darwin-rebuild switch` で適用する。
適用したあと、このリポジトリで `hk install` を実行する。

`hk install` は git hook を登録する。CI の検査のうち Build 以外が commit と push の前に走る。
詳細は [docs/ci.md](docs/ci.md#ローカルの-git-hook) にある。
