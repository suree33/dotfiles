# ryoppippi/dotfiles の .github/actions/update-flake-input（79e32fb, MIT, Copyright (c) 2022 Ryotaro "Justin" Kimura）を元にしている。

use flake-inputs.nu [root-input aged-commit aged-release locked-version]

const GITHUB_DATE = '%Y-%m-%dT%H:%M:%SZ'
const TRACKED_PACKAGES = {
    llm-agents: [amp claude-code codex crit herdr opencode2 pi]
}

def github-output [outputs: record] {
    $outputs | items {|key, value| $"($key)=($value)\n" } | str join | save --append $env.GITHUB_OUTPUT
}

def locked-input [name: string]: nothing -> record {
    nix flake metadata --json --no-write-lock-file
    | from json
    | get locks.nodes
    | root-input $in $name
    | default {}
    | get -o locked
    | default {}
}

def flake-ref [locked: record]: nothing -> string {
    $"github:($locked.owner? | default '')/($locked.repo? | default '')/($locked.rev? | default '')"
}

def package-version [flake_ref: string, package: string]: nothing -> string {
    try { nix eval --raw $"($flake_ref)#packages.x86_64-linux.($package).version" } catch { '' }
}

def package-versions [flake_ref: string, packages: list<string>]: nothing -> record {
    $packages
    | each {|package| {name: $package, version: (package-version $flake_ref $package)} }
    | where {|entry| $entry.version | is-not-empty }
    | reduce --fold {} {|entry, versions| $versions | insert $entry.name $entry.version }
}

def render-version-diff [before: record, after: record]: nothing -> string {
    $after
    | items {|package, version| {package: $package, before: ($before | get -o $package), after: $version} }
    | where {|change| $change.before != null and $change.before != $change.after }
    | each {|change| $"($change.package) ($change.before) → ($change.after)" }
    | str join ', '
}

def version-rows [before: record, after: record]: nothing -> list<string> {
    $after
    | items {|package, version|
        let previous = ($before | get -o $package | default 'N/A')
        let marker = if $previous == $version { '' } else { ' :arrow_up:' }
        $"| ($package) | `($previous)` | `($version)`($marker) |"
    }
}

def utc-timestamp [moment: datetime]: nothing -> string {
    $moment | date to-timezone UTC | format date $GITHUB_DATE
}

def has-changes [path: string]: nothing -> bool {
    (git diff --quiet -- $path | complete | get exit_code) != 0
}

def skip [reason: string] {
    print $reason
    github-output {updated: false}
    exit 0
}

def write-proposal [
    name: string
    current_version: string
    new_version: string
    versions_before: record
    versions_after: record
    version_diff: string
] {
    let title = match $version_diff {
        '' => $"chore\(nix): update flake input ($name) to ($new_version)"
        $diff => $"chore\(nix): update ($name) \(($diff))"
    }

    let note = match $env.SKIP_DELAY {
        'true' => ':zap: This input is configured to skip the release age check.'
        _ => $":hourglass: This update passed the ($env.MIN_AGE_DAYS)-day minimum release age check."
    }

    let rows = (version-rows $versions_before $versions_after)
    let versions_section = match $rows {
        [] => []
        $table => ['' '## Package Versions' '' '| Package | Old | New |' '|---------|-----|-----|' ...$table]
    }

    let body = [
        $"Automated update of flake input `($name)`."
        ''
        '## Changes'
        $"- **($name)**: `($current_version)` :arrow_right: `($new_version)`"
        ...$versions_section
        ''
        '## Notes'
        $note
        ''
        '---'
        'This PR was automatically created by the flake update workflow.'
    ] | str join "\n"

    let dir = $env.PROPOSAL_DIR
    mkdir $dir
    $title | save --force ($dir | path join title)
    $body | save --force ($dir | path join body.md)
    git diff --binary -- flake.lock | save --force ($dir | path join changes.patch)
    print $"Proposal: ($title)"
}

def main [] {
    let name = $env.INPUT_NAME
    let owner = $env.INPUT_OWNER
    let repo = $env.INPUT_REPO
    let skip_delay = ($env.SKIP_DELAY == 'true')
    let min_age = (($env.MIN_AGE_DAYS | into int) * 1day)
    let packages = ($TRACKED_PACKAGES | get -o $name | default [])
    let before = (locked-input $name)

    print $"=== Updating input: ($name) ==="
    print $"Current revision: ($before.rev? | default 'unknown')"
    print (match $skip_delay {
        true => 'Release age check: skipped'
        false => $"Minimum release age: ($min_age)"
    })

    let versions_before = (package-versions (flake-ref $before) $packages)
    if ($packages | is-not-empty) { print $"Current package versions: ($versions_before)" }

    let cutoff = (date now) - $min_age
    let target = if $skip_delay {
        if $name == 'gh-pr-todo' { skip 'gh-pr-todo requires the stable workflow.' }
        {status: 'skipped'}
    } else if $env.INPUT_TYPE != 'github' or ($owner | is-empty) or ($repo | is-empty) {
        skip $"($name) is not a GitHub input, so its release age cannot be checked. Skipping update."
    } else if $name == 'gh-pr-todo' {
        aged-release $owner $repo $cutoff
    } else {
        aged-commit $owner $repo $env.INPUT_REF $cutoff
    }

    match $target.status {
        'none' => (skip $"No eligible revision at least ($min_age) old. Skipping update.")
        'unavailable' => (skip '::warning::Could not query the aged target revision. Skipping update.')
        'found' => {
            print $"Target revision: ($target.sha | str substring ..<8) from (utc-timestamp $target.date)"
            if $target.sha == ($before.rev? | default '') {
                skip 'Target revision matches the current one. No update needed.'
            }
            let relationship = (gh api $"repos/($owner)/($repo)/compare/($before.rev)...($target.sha)" --jq '.status')
            if $relationship != 'ahead' {
                skip $"Target revision is ($relationship) relative to the current lock. Skipping to avoid a downgrade or branch change."
            }
        }
        _ => {}
    }

    let target_sha = if $target.status == 'found' { $target.sha } else { null }
    try {
        match $target_sha {
            null => { nix flake update $name }
            $sha => { nix flake update $name --override-input $name $"github:($owner)/($repo)/($sha)" }
        }
    } catch {
        print $"::error::Failed to update ($name)"
        exit 1
    }

    let after = (locked-input $name)
    print $"New revision: ($after.rev? | default 'unknown')"

    if $name == 'gh-pr-todo' and ($after.rev? | default '') != $target.sha {
        print $"::error::Updated ($name) to ($after.rev? | default 'unknown') instead of target ($target.sha)"
        exit 1
    }

    if not (has-changes 'flake.lock') { skip $"No changes detected for ($name)" }

    let versions_after = (package-versions (flake-ref $after) $packages)
    let version_diff = (render-version-diff $versions_before $versions_after)
    if ($version_diff | is-not-empty) { print $"Package version changes: ($version_diff)" }

    let new_version = (locked-version $after)
    write-proposal $name $env.CURRENT_VERSION $new_version $versions_before $versions_after $version_diff
    github-output {updated: true}
}
