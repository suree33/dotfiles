# flake.lock の形を評価時に検査する。nix eval と nix build がそのまま失敗して直し方を出す
{ lib }:
let
  lock = lib.importJSON ../../flake.lock;
  frequent = lib.importJSON ../../scripts/ci/frequent-inputs.json;
  # llm-agents は自前の nixpkgs で numtide のバイナリキャッシュに当てる（上流 README の推奨）
  ownNixpkgs = [ "llm-agents" ];
  rootInputs = lib.filterAttrs (_: lib.isString) lock.nodes.${lock.root}.inputs;
  node = ref: lock.nodes.${ref};
  tracked = lib.filterAttrs (
    _: ref: !((node ref).original ? rev) && !((node ref).original ? dir)
  ) rootInputs;
  # CI の stable 更新は GitHub のコミット日時で待機日数を測るので、それ以外の input は frequent に入れる
  stuck = lib.attrNames (
    lib.filterAttrs (name: ref: (node ref).locked.type != "github" && !lib.elem name frequent) tracked
  );
  duplicated = lib.attrNames (
    lib.filterAttrs (
      name: ref: lib.isString ((node ref).inputs.nixpkgs or [ ]) && !lib.elem name ownNixpkgs
    ) rootInputs
  );
in
{
  assertions = [
    {
      assertion = stuck == [ ];
      message = "flake input(s) ${lib.concatStringsSep ", " stuck} are not GitHub inputs, so CI's stable update would never pick them up. Add them to scripts/ci/frequent-inputs.json.";
    }
    {
      assertion = duplicated == [ ];
      message = "flake input(s) ${lib.concatStringsSep ", " duplicated} bring their own nixpkgs. Add inputs.nixpkgs.follows = \"nixpkgs\" in flake.nix, or list them in ownNixpkgs in nix/flake/lock-policy.nix with the reason.";
    }
  ];
}
