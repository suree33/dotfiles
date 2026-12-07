# skills/external/sources.yml の gist から SKILL.md を取り、出所（license と metadata）を足して skills/external/ に置く。

const ROOT = path self ../..
const MANIFEST = path self ../../skills/external/sources.yml
# SKILL.md は小さい。壊れた応答や巨大な応答で CI のメモリを使い切らないための上限
const MAX_FETCH_BYTES = 1048576

def fail [msg: string] {
    error make --unspanned {msg: $msg}
}

def is-record [value: any]: nothing -> bool {
    ($value | describe) starts-with 'record'
}

# 各行は改行を含めて返す。\n だけで区切るので、CRLF の行は \r\n で終わる
def split-lines [text: string]: nothing -> list<string> {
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

    let lines = split-lines $text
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
    {target: $"skills/external/($name)/SKILL.md", content: $content}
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

def main [] {
    let manifest = open --raw $MANIFEST | from yaml
    if not (is-record $manifest) or (($manifest.sources? | describe) !~ '^(list|table)') {
        fail 'sources.yml must contain a sources list'
    }

    let rendered = $manifest.sources | each {|entry|
        if not (is-record $entry) { fail 'each source must be a mapping' }
        render $entry (fetch ($entry.gist? | default ''))
    }
    if ($rendered.target | uniq | length) != ($rendered | length) {
        fail 'sources.yml contains duplicate skill names'
    }

    let changes = $rendered | where {|item|
        let destination = $ROOT | path join $item.target
        not ($destination | path exists) or (open --raw $destination) != $item.content
    }
    if ($changes | is-not-empty) {
        # 置き換えを同じファイルシステム上の mv にするため、一時ディレクトリを repo の中に作る
        let temporary = mktemp --directory --tmpdir-path $ROOT
        let staged = $temporary | path join staged
        let backups = $temporary | path join backups
        for item in $changes {
            let path = $staged | path join $item.target
            mkdir ($path | path dirname)
            $item.content | save $path
        }

        try {
            for item in $changes {
                let destination = $ROOT | path join $item.target
                mkdir ($destination | path dirname)
                if ($destination | path exists) {
                    let backup = $backups | path join $item.target
                    mkdir ($backup | path dirname)
                    cp --preserve [mode timestamps] $destination $backup
                }
                mv --force ($staged | path join $item.target) $destination
            }
        } catch {|error|
            # staged から消えたファイルが置き換え済みのもの
            for item in ($changes | reverse | where {|item| not ($staged | path join $item.target | path exists) }) {
                let destination = $ROOT | path join $item.target
                let backup = $backups | path join $item.target
                if ($backup | path exists) { mv --force $backup $destination } else { rm --force $destination }
            }
            rm --recursive --force $temporary
            $error.raw
        }
        rm --recursive --force $temporary
    }

    for item in $rendered {
        print (if $item.target in $changes.target { $"updated: ($item.target)" } else { $"unchanged: ($item.target)" })
    }
}
