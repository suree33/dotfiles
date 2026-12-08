{ lib, ... }:
let
  inherit (import ../../../../flake.nix) nixConfig;
in
{
  home.file.".config/nix/nix.conf".text = lib.concatStrings (
    lib.mapAttrsToList (name: value: "${name} = ${toString value}\n") nixConfig
  );
}
