# ryoppippi/dotfiles の .github/actions/discover-flake-inputs（79e32fb, MIT, Copyright (c) 2022 Ryotaro "Justin" Kimura）を元にしている。

use flake-inputs.nu [root-input locked-version skill-inputs]

const FREQUENT_INPUTS = [llm-agents rex]
# スキルは上流の最新版を使うので、公開から日数を待たずに追従する
const SKILLS_NIX = path self ../../nix/modules/home/programs/agent-skills/skills.nix

def matrix-entry [name: string, node: record]: nothing -> record {
    {
        name: $name
        current_version: (locked-version $node.locked)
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

    let frequent_inputs = $FREQUENT_INPUTS ++ (skill-inputs (open --raw $SKILLS_NIX))
    let nodes = (nix flake metadata --json --no-write-lock-file | from json | get locks.nodes)
    let entries = (
        $nodes.root.inputs
        | columns
        | sort
        | where {|name| ($name in $frequent_inputs) == $frequent }
        # follows（ノード名ではなくパスの配列）は参照先の更新に任せる
        | where {|name| ($nodes.root.inputs | get $name | describe) == 'string' }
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
