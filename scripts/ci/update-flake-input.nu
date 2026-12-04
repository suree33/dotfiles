# flake input を 1 つ更新し、変わったら更新案を $PROPOSAL_DIR に書く。
# PR は出さない。App のトークンを持つ publish ジョブ（scripts/ci/publish-updates.sh）が出す。
# ryoppippi/dotfiles の .github/actions/update-flake-input（79e32fb, MIT, Copyright (c) 2022 Ryotaro "Justin" Kimura）を元にしている。
#
# 入力（環境変数）: INPUT_NAME, INPUT_TYPE, INPUT_OWNER, INPUT_REPO, INPUT_REF, CURRENT_VERSION, SKIP_DELAY,
#   MIN_AGE_DAYS, PROPOSAL_DIR, GH_TOKEN（上流のコミット履歴を引く読み取り用）
# 出力: $PROPOSAL_DIR/{title,body.md,changes.patch}、$GITHUB_OUTPUT に updated=true|false

use flake-inputs.nu [root-input aged-commit]

const GITHUB_DATE = '%Y-%m-%dT%H:%M:%SZ'
# PR タイトルに版を出すパッケージ。それ以外の input はリビジョンだけを出す
const TRACKED_PACKAGES = {
    llm-agents: [amp claude-code codex crit herdr opencode2 pi]
}

def github-output [outputs: record] {
    $outputs | items {|key, value| $"($key)=($value)\n" } | str join | save --append $env.GITHUB_OUTPUT
}

# flake.lock にいま記録されている input の `locked`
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

# input がパッケージを消したり改名したりしうるので、評価の失敗は「この版には無い」と扱う
def package-version [flake_ref: string, package: string]: nothing -> string {
    try { nix eval --raw $"($flake_ref)#packages.x86_64-linux.($package).version" } catch { '' }
}

def package-versions [flake_ref: string, packages: list<string>]: nothing -> record {
    $packages
    | each {|package| {name: $package, version: (package-version $flake_ref $package)} }
    | where {|entry| $entry.version | is-not-empty }
    | reduce --fold {} {|entry, versions| $versions | insert $entry.name $entry.version }
}

# 版が変わったパッケージ。片側にしか無いものは前後の組が無いので出さない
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

# 更新しないことを報告して終わる。flake.lock は触らない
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
    # 版が動いたときは、リビジョンより版のほうが伝わるのでタイトルに出す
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

    # 新しすぎるコミットを flake.lock に書いてから戻すより、先に取り込む版を決める。
    # 公開からの日数は GitHub の履歴で確かめるので、GitHub 以外の input は待つ設定なら上げない
    let target = if $skip_delay {
        {status: 'skipped'}
    } else if $env.INPUT_TYPE != 'github' or ($owner | is-empty) or ($repo | is-empty) {
        skip $"($name) is not a GitHub input, so its release age cannot be checked. Skipping update."
    } else {
        aged-commit $owner $repo $env.INPUT_REF ((date now) - $min_age)
    }

    match $target.status {
        'none' => (skip $"No commit older than ($min_age) found. Skipping update.")
        # 公開からの日数を確かめられない回は、最新に上げずに見送る
        'unavailable' => (skip '::warning::Could not query commit history. Skipping update.')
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

    if not (has-changes 'flake.lock') { skip $"No changes detected for ($name)" }

    let after = (locked-input $name)
    print $"New revision: ($after.rev? | default 'unknown')"

    let versions_after = (package-versions (flake-ref $after) $packages)
    let version_diff = (render-version-diff $versions_before $versions_after)
    if ($version_diff | is-not-empty) { print $"Package version changes: ($version_diff)" }

    let new_version = ($after.rev? | default 'unknown' | str substring ..<8)
    write-proposal $name $env.CURRENT_VERSION $new_version $versions_before $versions_after $version_diff
    github-output {updated: true}
}
