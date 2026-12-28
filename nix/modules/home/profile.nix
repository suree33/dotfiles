{ lib, ... }:
{
  options.my.profile = lib.mkOption {
    type = lib.types.enum [
      "personal"
      "work"
    ];
    default = "personal";
    description = "Home Manager の利用環境";
  };
}
