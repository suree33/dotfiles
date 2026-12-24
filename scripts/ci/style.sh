#!/usr/bin/env bash
set -euo pipefail

# Nix と Python の書式・lint を、拡張子ごとに担当の道具へ振り分ける。
# 引数を省くと追跡外も含めた全ファイル、ディレクトリを渡すとその中だけが対象になる。

mode=${1:?usage: style.sh fmt|fmt-check|lint [path...]}
shift

nix=()
py=()
for path in "${@:-.}"; do
  if [ ! -e "$path" ]; then
    echo "style.sh: no such file or directory: $path" >&2
    exit 2
  fi
  case $path in
    *.nix) nix+=("$path") ;;
    *.py) py+=("$path") ;;
    *)
      while IFS= read -r file; do
        case $file in
          *.nix) nix+=("$file") ;;
          *.py) py+=("$file") ;;
        esac
      done < <(git ls-files -co --exclude-standard -- "$path")
      ;;
  esac
done

case $mode in
  fmt | fmt-check)
    check=
    [ "$mode" = fmt-check ] && check=--check
    [ ${#nix[@]} -eq 0 ] || nixfmt $check "${nix[@]}"
    [ ${#py[@]} -eq 0 ] || ruff format $check --force-exclude "${py[@]}"
    ;;
  lint)
    # statix は対象を 1 つしか取らない
    for file in "${nix[@]}"; do
      statix check -- "$file"
    done
    [ ${#nix[@]} -eq 0 ] || deadnix "${nix[@]}"
    [ ${#py[@]} -eq 0 ] || ruff check --force-exclude "${py[@]}"
    ;;
  *)
    echo "style.sh: unknown mode: $mode" >&2
    exit 2
    ;;
esac
