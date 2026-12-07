{ pkgs, ... }:
let
  inherit (pkgs) hello;
in
{
  hello = hello;
}
