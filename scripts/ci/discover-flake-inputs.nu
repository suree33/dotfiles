# flake.lock の root input から、update ジョブの matrix を作る。
# ryoppippi/dotfiles の .github/actions/discover-flake-inputs（79e32fb, MIT, Copyright (c) 2022 Ryotaro "Justin" Kimura）を元にしている。
#
#   nu scripts/ci/discover-flake-inputs.nu stable    # FREQUENT_INPUTS 以外。公開から 3 日待つ
#   nu scripts/ci/discover-flake-inputs.nu frequent  # FREQUENT_INPUTS だけ。待たない

use flake-inputs.nu root-input

# 公開を待たずに数時間ごとに取り込む input。stable と frequent の振り分けはここだけで決める
const FREQUENT_INPUTS = [llm-agents agent-skills]

# update ジョブが受け取る matrix の 1 件。`ref` は既定ブランチを追う input では空にする
def matrix-entry [name: string, node: record]: nothing -> record {
    {
        name: $name
        current_version: ($node.locked.rev? | default 'unknown' | str substring ..<8)
        owner: ($node.original.owner? | default '')
        repo: ($node.original.repo? | default '')
        ref: ($node.original.ref? | default '')
        type: ($node.original.type? | default '')
    }
}

def main [mode: string] {
    let frequent = match $mode {
        'stable' => false
        'frequent' => true
        _ => { error make {msg: $"mode は stable か frequent: ($mode)"} }
    }

    let nodes = (nix flake metadata --json --no-write-lock-file | from json | get locks.nodes)
    let entries = (
        $nodes.root.inputs
        | columns
        | sort
        | where {|name| ($name in $FREQUENT_INPUTS) == $frequent }
        # follows（ノード名ではなくパスの配列）は参照先の更新に任せる
        | where {|name| ($nodes.root.inputs | get $name | describe) == 'string' }
        # コミットを固定した input（URL に rev がある）は上げない。dir 付きの input は update が dir を扱わないので対象にしない
        | where {|name| (root-input $nodes $name | get -o original.rev) == null and (root-input $nodes $name | get -o original.dir) == null }
        | each {|name| matrix-entry $name (root-input $nodes $name) }
    )

    print $"($mode): ($entries | get name | str join ' ')"
    let output = $"matrix=({include: $entries} | to json --raw)\nhas-updates=($entries | is-not-empty)\n"
    match ($env.GITHUB_OUTPUT? | default '') {
        '' => (print $output)
        $file => ($output | save --append $file)
    }
}
