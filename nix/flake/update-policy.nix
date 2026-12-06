# CI の stable 更新は GitHub のコミット日時で待機日数を測る。それ以外の input は frequent に入れないと永久に上がらない
{ lib }:
let
  lock = lib.importJSON ../../flake.lock;
  frequent = lib.importJSON ../../scripts/ci/frequent-inputs.json;
  rootInputs = lock.nodes.${lock.root}.inputs;
  tracked = lib.filterAttrs (
    _: ref:
    lib.isString ref && !(lock.nodes.${ref}.original ? rev) && !(lock.nodes.${ref}.original ? dir)
  ) rootInputs;
  stuck = lib.attrNames (
    lib.filterAttrs (
      name: ref: lock.nodes.${ref}.locked.type != "github" && !lib.elem name frequent
    ) tracked
  );
in
{
  assertions = [
    {
      assertion = stuck == [ ];
      message = "flake input(s) ${lib.concatStringsSep ", " stuck} are not GitHub inputs, so CI's stable update would never pick them up. Add them to scripts/ci/frequent-inputs.json.";
    }
  ];
}
