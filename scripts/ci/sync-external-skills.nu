use authoring-guides.nu

const ROOT = path self ../..
const MANIFEST = path self external-skills.yml
const MAX_FETCH_BYTES = 1048576

def fail [msg: string] {
    error make --unspanned {msg: $msg}
}

def is-record [value: any]: nothing -> bool {
    ($value | describe) starts-with 'record'
}

def split-keeping-line-endings [text: string]: nothing -> list<string> {
    let parts = $text | split row "\n"
    let lines = $parts | drop 1 | each {|line| $line + "\n" }
    if ($parts | last) == '' { $lines } else { $lines | append ($parts | last) }
}

def bare [line: string]: nothing -> string {
    $line | str replace --regex '[\r\n]+$' ''
}

def frontmatter [text: string]: nothing -> record {
    if ($text | str trim) == '' { fail 'fetched SKILL.md is empty' }
    let head = $text | str trim --left | str lowercase
    if ($head starts-with '<!doctype html') or ($head starts-with '<html') {
        fail 'fetched SKILL.md is HTML'
    }

    let lines = split-keeping-line-endings $text
    if ($lines | is-empty) or (bare ($lines | first)) != '---' {
        fail 'fetched SKILL.md has no frontmatter'
    }
    let closing = $lines | enumerate | skip 1 | where {|row| (bare $row.item) == '---' } | get -o 0.index
    if $closing == null { fail 'fetched SKILL.md has unterminated frontmatter' }

    # from yaml は重複キーを拒否する
    let data = $lines | slice 1..<$closing | str join | from yaml
    if not (is-record $data) { fail 'SKILL.md frontmatter must be a mapping' }
    {lines: $lines, closing: $closing, data: $data}
}

def metadata-end [lines: list<string>, start: int, closing: int]: nothing -> int {
    $lines
    | enumerate
    | slice ($start + 1)..<$closing
    | where {|row| ($row.item | str trim) != '' and not ($row.item =~ '^[ \t#]') }
    | get -o 0.index
    | default $closing
}

export def render [entry: any, text: string]: nothing -> record<target: string, content: string> {
    let required = [gist name author license]
    if not (is-record $entry) or ($required | any {|key|
        let value = $entry | get -o $key
        ($value | describe) != 'string' or $value == ''
    }) {
        fail $"manifest entry requires non-empty strings: ($required | str join ', ')"
    }

    let name = $entry.name
    if ($name | str length) > 64 or not ($name =~ '^[a-z0-9]+(?:-[a-z0-9]+)*$') {
        fail $"invalid skill name: ($name | to nuon)"
    }

    let parsed = frontmatter $text
    let lines = $parsed.lines
    let closing = $parsed.closing
    let fm = $parsed.data
    if ($fm | get -o name) != $name {
        fail $"frontmatter name ($fm | get -o name | to nuon) does not match manifest name ($name | to nuon)"
    }

    let expected = {license: $entry.license, author: $entry.author, source: $entry.gist}
    let license_present = 'license' in ($fm | columns)
    if $license_present and $fm.license != $expected.license {
        fail $"license conflicts with manifest: ($fm.license | to nuon)"
    }

    let metadata_present = 'metadata' in ($fm | columns)
    if $metadata_present and not (is-record $fm.metadata) {
        fail 'frontmatter metadata must be a mapping'
    }
    let metadata = $fm.metadata? | default {}
    for key in [author source] {
        if $key in ($metadata | columns) and ($metadata | get $key) != ($expected | get $key) {
            fail $"metadata.($key) conflicts with manifest: ($metadata | get $key | to nuon)"
        }
    }

    let newline = if ($lines | first | str ends-with "\r\n") { "\r\n" } else { "\n" }
    let missing = [author source] | where {|key| $key not-in ($metadata | columns) }
    mut insertions = []
    if not $license_present {
        $insertions ++= [{at: $closing, line: $"license: ($expected.license)($newline)"}]
    }
    if not $metadata_present {
        $insertions ++= [
            {at: $closing, line: $"metadata:($newline)"}
            {at: $closing, line: $"  author: ($expected.author)($newline)"}
            {at: $closing, line: $"  source: ($expected.source)($newline)"}
        ]
    } else if ($missing | is-not-empty) {
        let metadata_line = $lines
            | enumerate
            | slice 1..<$closing
            | where {|row| $row.item =~ '^metadata\s*:\s*(?:#.*)?(?:\r?\n)?$' }
            | get -o 0.index
        if $metadata_line == null { fail 'partial metadata must use block-style YAML' }
        let at = metadata-end $lines $metadata_line $closing
        $insertions ++= ($missing | each {|key| {at: $at, line: $"  ($key): ($expected | get $key)($newline)"} })
    }

    let additions = $insertions
    let content = $lines
        | enumerate
        | each {|row| $additions | where at == $row.index | get line | append $row.item | str join }
        | str join
    {target: $"plugins/ja-writing/skills/($name)/SKILL.md", content: $content}
}

export def raw-skill-url [gist_url: string]: nothing -> string {
    let parsed = try { $gist_url | url parse } catch { fail $"unsupported gist URL: ($gist_url | to nuon)" }
    let parts = $parsed.path | str trim --char '/' | split row '/'
    let netloc_ok = $parsed.host == 'gist.github.com' and $parsed.port == '' and $parsed.username == '' and $parsed.password == ''
    if $parsed.scheme != 'https' or not $netloc_ok or ($parts | length) != 2 {
        fail $"unsupported gist URL: ($gist_url | to nuon)"
    }
    $"https://gist.githubusercontent.com/($parts.0)/($parts.1)/raw/SKILL.md"
}

def fetch [gist_url: string]: nothing -> string {
    # http get には応答サイズの上限が無いので curl を使う
    let result = ^curl --fail --silent --show-error --location --max-time 30 --max-filesize $MAX_FETCH_BYTES --user-agent Suree33-agent-skills-sync (raw-skill-url $gist_url) | complete
    if $result.exit_code == 63 { fail $"fetched SKILL.md exceeds ($MAX_FETCH_BYTES) bytes" }
    if $result.exit_code != 0 { fail $"fetching ($gist_url) failed: ($result.stderr | str trim)" }
    if ($result.stdout | describe) != 'string' { fail $"fetched SKILL.md is not UTF-8: ($gist_url)" }
    if ($result.stdout | encode utf-8 | bytes length) > $MAX_FETCH_BYTES {
        fail $"fetched SKILL.md exceeds ($MAX_FETCH_BYTES) bytes"
    }
    $result.stdout
}

def write-changes [changes: list] {
    if ($changes | is-empty) { return }

    # 同じファイルシステム上で mv できるように、repo 内に準備する。
    let temporary = mktemp --directory --tmpdir-path $ROOT
    mut applied = []
    let failure = try {
        let operations = $changes
            | sort-by {|item| $item.content != null }
            | enumerate
            | each {|entry|
                let item = $entry.item
                let staged = if $item.content != null {
                    let path = $temporary | path join $"new-($entry.index)"
                    $item.content | save --raw $path
                    if ($item.executable? | default false) { ^chmod +x $path }
                    $path
                }
                {item: $item, staged: $staged, backup: ($temporary | path join $"old-($entry.index)")}
            }

        for op in $operations {
            let target = $op.item.target
            let parts = $target | split row '/'
            if ($parts | any {|part| $part =~ '^\.*$' }) { fail $"invalid target: ($target)" }
            mut parent = $ROOT
            for part in ($parts | drop 1) {
                $parent = $parent | path join $part
                match ($parent | path type) {
                    dir => {}
                    null => {
                        mkdir $parent
                        $applied ++= [{path: $parent, backup: null}]
                    }
                    _ => { fail $"expected directory: ($parent)" }
                }
            }

            let path = $ROOT | path join $target
            let backup = match ($path | path type) {
                file => {
                    if 'previous' in $op.item {
                        let mode = ls -laD $path | get 0.mode
                        let current = {content: (open --raw $path), executable: ($mode =~ '^..[xs]')}
                        if $current != $op.item.previous {
                            fail $"local changes would be lost: ($target)"
                        }
                    }
                    $op.backup
                }
                dir => {
                    if $op.staged == null or (ls --all $path | is-not-empty) { fail $"expected file: ($path)" }
                    mv $path $op.backup
                    $applied ++= [{path: $path, backup: $op.backup}]
                    null
                }
                null => { null }
                _ => { fail $"expected file: ($path)" }
            }
            if $op.staged == null {
                if $backup == null { continue }
                mv $path $op.backup
            } else {
                if $backup != null { cp --preserve [mode timestamps] $path $backup }
                mv --force $op.staged $path
            }
            $applied ++= [{path: $path, backup: $backup}]
        }
        null
    } catch {|error| $error }

    if $failure != null {
        for item in ($applied | reverse) {
            if $item.backup == null { rm $item.path } else { mv --force $item.backup $item.path }
        }
    }
    rm --recursive --force $temporary
    if $failure != null { $failure.raw }
}

def main [] {
    let manifest = open --raw $MANIFEST | from yaml
    if not (is-record $manifest) or (($manifest.sources? | describe) !~ '^(list|table)') {
        fail 'sources.yml must contain a sources list'
    }

    let gists = $manifest.sources | each {|entry|
        if not (is-record $entry) { fail 'each source must be a mapping' }
        render $entry (fetch ($entry.gist? | default ''))
    }
    let guides = authoring-guides
    let rendered = $gists ++ $guides
    if ($rendered.target | uniq | length) != ($rendered | length) {
        fail 'multiple updates target the same file'
    }

    let changed_gists = $gists | where {|item|
        let destination = $ROOT | path join $item.target
        ($destination | path type) != 'file' or ($destination | path expand) != $destination or (open --raw $destination) != $item.content
    }
    let changes = $changed_gists ++ $guides
    write-changes $changes

    for item in $rendered {
        print (if $item.target in $changes.target { $"updated: ($item.target)" } else { $"unchanged: ($item.target)" })
    }
}
