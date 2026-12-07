{ lib, ... }:
let
  # flake.nix の nixConfig と同じ値を、flake 外の nix コマンド向けに nix.conf へ書く
  inherit (import ../../../../flake.nix) nixConfig;
in
{
  home.file.".config/nix/nix.conf".text = lib.concatStrings (
    lib.mapAttrsToList (name: value: "${name} = ${toString value}\n") nixConfig
  );
}
