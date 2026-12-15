const REFERENCES = 'plugins/skill-authoring/skills/skill-authoring/references'
const ROOT = path self ../..
const NOTICE_NAME = '(?i)^(?:licen[cs]es?|notices?|copying|copyright|authors|patents|attributions?|third[-_ ]?party(?:[-_ ]?notices?)?)'
const NOTICE_DIR = $NOTICE_NAME + '$'
const NOTICE_FILE = $NOTICE_NAME + '([._ -]|$)|\.license$'
const FILE_MODES = ['000000' '100644' '100755']

def blob [repo: path, object: string] {
    if $object =~ '^0+$' { return null }
    let file = ^git -C $repo cat-file blob $object | complete
    if $file.exit_code != 0 or ($file.stdout | describe) != 'string' or ($file.stdout | str contains (char nul)) {
        error make {msg: $"cannot read ($object) as text: ($file.stderr)"}
    }
    $file.stdout
}

# 未使用の通知に透明な要素が残り、ほかの表示切替と合わせて Tirith が警告する。
def adapt-viewer [html: string] {
    let viewer = $html
        | str replace --regex '(?m)^    /\* ---- Toast ---- \*/\n    \.toast \{[^}]*\}\n    \.toast\.visible \{[^}]*\}\n' ''
        | str replace "  <!-- Toast -->\n  <div class=\"toast\" id=\"toast\"></div>\n\n" ''
        | str replace --regex '(?m)^    // ---- Toast ----\n    function showToast\(message\) \{[^}]*\}\n\n' ''
    if $viewer =~ '(?i)\b(?:show)?toast\b' {
        error make {msg: 'review upstream toast usage in eval-viewer/viewer.html'}
    }
    if $viewer == $html { return $html }
    $viewer | str replace --regex '(?i)^(?:<!doctype html>\r?\n)?' "$0<!-- Modified by suree33: removed the unused toast styles, element and function. -->\n"
}

def render [name: string, text] {
    if $text == null { return null }
    match $name {
        'SKILL-MECHANICS.md' => { $text | str replace --all 'SKILL.md' 'guide.md' }
        'eval-viewer/viewer.html' => { adapt-viewer $text }
        _ => $text
    }
}

def notices [text] {
    $text | default '' | lines
    | where {|line| $line =~ '(?i)copyright|©|SPDX-(?:License-Identifier|FileCopyrightText)|^\s*licen[cs]e:|licensed under|all rights reserved' }
}

def notice-path [path: string, scope: list<string>] {
    let parts = $path | path split
    for part in ($parts | drop 1 | enumerate) {
        let expected = $scope | get --optional $part.index
        if $part.item == $expected { continue }
        if $part.item =~ $NOTICE_DIR { return true }
        if $expected != null { return false }
    }
    ($parts | last) =~ $NOTICE_FILE
}

def changes [repo: path, source: record] {
    let directory = $REFERENCES | path join ($source.path | path basename)
    let license = $ROOT | path join $directory ($source.license | path basename)
    if (blob $repo $"main:($source.license)") != (open --raw $license) {
        error make {msg: $"($source.repo) license changed; review before redistributing"}
    }

    # 改名は削除と追加に分け、前回の同期元になかったローカルファイルを残す。
    let diff = ^git -C $repo diff-tree --no-commit-id --no-renames --raw --no-abbrev -r -z $source.revision main
    let prefix = $source.path + '/'
    let scope = $source.path | path split
    $diff | split row (char nul) | drop 1 | chunks 2 | each {|entry|
        let path = $entry.1
        if (notice-path $path $scope) {
            error make {msg: $"($source.repo) review license or notice change: ($path)"}
        }
        if not ($path starts-with $prefix) { return null }

        let file = $entry.0 | parse ':{before} {after} {old} {new} {status}' | first
        let relative = $path | str replace $prefix ''
        if $file.before not-in $FILE_MODES or $file.after not-in $FILE_MODES {
            error make {msg: $"($source.repo) special file: ($path)"}
        }
        if $relative =~ '(?i)[[:cntrl:]\\]|(^|/)(\.+|\.git(?:attributes|ignore|modules)?|\.envrc)(/|$)' {
            error make {msg: $"($source.repo) unsafe path: ($path)"}
        }
        let name = if $relative == 'SKILL.md' and $file.status != 'D' {
            'guide.md'
        } else if $relative =~ '(?i)^guide\.md(/|$)|(^|/)skill\.md(/|$)' {
            error make {msg: $"($source.repo) review skill entry point: ($path)"}
        } else { $relative }

        let old = blob $repo $file.old
        let new = blob $repo $file.new
        if (notices $old) != (notices $new) {
            error make {msg: $"($source.repo) review rights notice in ($path)"}
        }
        {
            target: ($directory | path join $name)
            previous: {content: (render $name $old), executable: ($file.before == '100755')}
            content: (render $name $new)
            executable: ($file.after == '100755')
        }
    }
}

export def main [] {
    let manifest = $REFERENCES | path join sources.json
    let results = open ($ROOT | path join $manifest) | each {|source|
        let repo = mktemp --directory
        try {
            if $source.revision !~ '^[0-9a-f]{40}$' { error make {msg: 'invalid upstream revision'} }
            ^git init --quiet --bare $repo
            ^git -C $repo fetch --quiet --depth 1 --no-tags $"https://github.com/($source.repo).git" refs/heads/main:refs/heads/main $source.revision
            let files = changes $repo $source
            let revision = if ($files | is-empty) {
                $source.revision
            } else {
                ^git -C $repo rev-parse main | str trim
            }
            {source: ($source | update revision $revision), files: $files}
        } finally {
            rm -r $repo
        }
    }
    let updates = $results.files | flatten
    if ($updates | is-empty) { return [] }
    $updates | append {target: $manifest, content: (($results.source | to json --indent 2) + "\n")}
}
