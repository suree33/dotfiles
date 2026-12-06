# Agent 向けの散文ルールを機械的に検査する。

use flake-inputs.nu [update-coverage-errors]

const INTERACTIVE_FIX = "guard it with 'if status is-interactive' or 'status is-interactive; or return'"
const DARWIN_FIX = "the consuming flake sets user and host names; remove it from nix/modules/darwin"
const DARWIN_PATTERN = '(/Users/|homeDirectory|home\.username|hostName|HostName|computerName|\bprimaryUser\s*=)'
const BASHISMS = [
    [pattern, message];
    ['export ', "'export' is bash syntax; use 'set -gx'"]
    ['[[', "'[[' is bash syntax; use 'test' or 'string match'"]
]
const PUBLIC_EMAIL_DOMAINS = ['sur33.com' 'users.noreply.github.com' 'openai.com' 'example.com' 'example.invalid']
const EMAIL = '(?<address>[A-Za-z0-9._%+-]+@(?<domain>[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}))'

def fish-files [root: path]: nothing -> list<path> {
    glob $"($root)/**/*.fish" | sort
}

# code はコメントを除いた行の中身
def numbered-lines [file: path]: nothing -> table<file: path, line: int, text: string, code: string> {
    open --raw $file
    | decode utf-8
    | lines
    | enumerate
    | each {|row|
        {
            file: $file
            line: ($row.index + 1)
            text: $row.item
            code: ($row.item | str replace --regex '#.*$' '' | str trim)
        }
    }
}

def fish-lines [root: path]: nothing -> table {
    fish-files $root | each {|file| numbered-lines $file } | flatten
}

export def check-fish-syntax [root: path]: nothing -> list<string> {
    fish-files $root
    | each {|file| {file: $file, result: (^fish --no-execute $file | complete)} }
    | where result.exit_code != 0
    | each {|it| $"($it.file): fish cannot parse this file; fix the syntax [fish --no-execute ($it.file)]:\n($it.result.stderr | str trim)" }
}

export def check-fish-functions [root: path]: nothing -> list<string> {
    glob $"($root)/functions/*.fish"
    | sort
    | each {|file| {file: $file, name: ($file | path parse | get stem)} }
    | where {|it|
        numbered-lines $it.file
        | get code
        | all {|code| ($code | parse --regex '^function\s+(?<name>\S+)' | get --optional 0.name) != $it.name }
    }
    | each {|it| $"($it.file): functions/($it.name).fish must define 'function ($it.name)'; rename the file or define the function" }
}

export def check-fish-path [root: path]: nothing -> list<string> {
    fish-lines $root
    | where code =~ '^set\s' and code =~ '\bPATH\b'
    | each {|l| $"($l.file):($l.line): set ... PATH is not fish style; use fish_add_path" }
}

export def check-fish-interactive [root: path]: nothing -> list<string> {
    [($root | path join config.fish)] ++ (glob $"($root)/conf.d/*.fish" | sort)
    | where {|file| $file | path exists }
    | each {|file|
        let lines = numbered-lines $file
        let guard = $lines | where code =~ 'status is-interactive' | get --optional 0.line | default (($lines | length) + 1)
        $lines | where code =~ '^(abbr|bind)(\s|$)' and line < $guard
    }
    | flatten
    | each {|l| $"($l.file):($l.line): interactive-only '($l.code | split row ' ' | first)' runs before 'status is-interactive'; ($INTERACTIVE_FIX)" }
}

export def check-fish-bashisms [root: path]: nothing -> list<string> {
    let lines = fish-lines $root
    $BASHISMS
    | each {|rule|
        $lines
        | where {|l| $l.code | str contains $rule.pattern }
        | each {|l| $"($l.file):($l.line): ($rule.message)" }
    }
    | flatten
}

def startup-result [args: list<string>, home: path, xdg: path]: nothing -> record {
    let path = [fish cat] | each {|bin| which $bin | get 0.path | path dirname } | str join (char esep)
    with-env {HOME: $home, XDG_CONFIG_HOME: $xdg, PATH: $path} { ^fish ...$args | complete }
}

def startup-violations [label: string]: record -> list<string> {
    let result = $in
    let stdout = $result.stdout | str trim
    let stderr = $result.stderr | str trim
    [
        [failed, message];
        [($result.exit_code != 0), $"fish ($label) startup exited with ($result.exit_code); make every startup file succeed"]
        [($stdout != ''), $"fish ($label) startup wrote to stdout; keep startup silent:\n($stdout)"]
        [($stderr != ''), $"fish ($label) startup wrote to stderr; guard optional tools and silence failures:\n($stderr)"]
    ]
    | where failed
    | get message
}

export def check-fish-behavior [root: path]: nothing -> list<string> {
    let tmp = mktemp -d
    let xdg = $tmp | path join xdg
    let home = $tmp | path join home
    let violations = try {
        mkdir $xdg $home
        cp -r $root ($xdg | path join fish)
        [
            [label, args];
            [non-interactive, [-c 'status is-interactive; and exit 1; exit 0']]
            [interactive, [-i -c 'status is-interactive; or exit 1']]
        ]
        | each {|run| startup-result $run.args $home $xdg | startup-violations $run.label }
        | flatten
    } catch {|err|
        rm -rf $tmp
        error make $err
    }
    rm -rf $tmp
    $violations
}

export def check-fish [root: path]: nothing -> list<string> {
    [
        (check-fish-syntax $root)
        (check-fish-functions $root)
        (check-fish-path $root)
        (check-fish-interactive $root)
        (check-fish-bashisms $root)
        (check-fish-behavior $root)
    ]
    | flatten
}

def just-names [justfile: path]: nothing -> list<string> {
    let dump = ^just --justfile $justfile --dump --dump-format json | from json
    ($dump.recipes | columns) ++ ($dump.aliases | columns)
}

def code-spans [text: string]: nothing -> list<string> {
    $text | parse --regex '`(?<code>[^`]+)`' | get code
}

def is-path-token [token: string]: nothing -> bool {
    let placeholder = ['<' '{' '*' '$'] | any {|char| $token | str contains $char }
    let repo_path = ($token in ['flake.nix' 'justfile']) or (['nix/' 'scripts/' 'chezmoi/' '.github/' 'docs/'] | any {|prefix| $token | str starts-with $prefix })
    $repo_path and not $placeholder
}

def trim-token [token: string]: nothing -> string {
    $token | str replace --all --regex '^[(\[{]+' '' | str replace --all --regex '[)\].,;:}]+$' ''
}

# フェンス行そのものは落とし、各行にフェンスの内側かどうかを付ける
def doc-lines [file: path]: nothing -> table {
    let lines = numbered-lines $file
    let fences = $lines | where {|l| $l.text | str trim | str starts-with '```' } | get line
    $lines
    | where line not-in $fences
    | insert fenced {|l| ($fences | where {|fence| $fence < $l.line } | length) mod 2 == 1 }
}

export def check-docs [root: path, files: list<string>]: nothing -> list<string> {
    let recipes = just-names ($root | path join justfile)
    $files
    | each {|file|
        doc-lines ($root | path join $file)
        | each {|l|
            let spans = code-spans $l.text
            let code = if $l.fenced { $l.text } else { $spans | str join ' ' }
            let recipe_errors = $code
                | parse --regex '\bjust\s+(?<recipe>[A-Za-z0-9_.-]+)'
                | get recipe
                | where {|recipe| $recipe not-in $recipes }
                | each {|recipe| $"($file):($l.line): just recipe '($recipe)' does not exist; fix the name or add the recipe" }
            let path_errors = if $l.fenced { [] } else {
                $spans
                | each {|span| $span | split row ' ' }
                | flatten
                | each {|raw| trim-token $raw }
                | where {|token| (is-path-token $token) and not ($root | path join $token | path exists) }
                | each {|token| $"($file):($l.line): ($token) does not exist; update the path" }
            }
            $recipe_errors ++ $path_errors
        }
        | flatten
    }
    | flatten
}

export def check-justfile [justfile: path]: nothing -> list<string> {
    ^just --justfile $justfile --dump --dump-format json
    | from json
    | get recipes
    | transpose name recipe
    | where {|row| not $row.recipe.private and ($row.recipe.doc? | default '' | str trim) == '' }
    | each {|row| $"($justfile): recipe '($row.name)' has no doc comment; add a '# ...' line above it" }
}

export def check-darwin [root: path]: nothing -> list<string> {
    glob $"($root)/**/*"
    | where {|file| ($file | path type) == 'file' }
    | sort
    | each {|file| numbered-lines $file }
    | flatten
    | where text =~ $DARWIN_PATTERN
    | each {|l| $"($l.file):($l.line): hard-coded user or host setting; ($DARWIN_FIX)" }
}

export def check-emails [root: path, files: list<string>]: nothing -> list<string> {
    $files
    | where {|file| ($root | path join $file | path type) == 'file' }
    | each {|file|
        numbered-lines ($root | path join $file)
        | each {|l|
            $l.text
            | parse --regex $EMAIL
            | where {|found| ($found.domain | str lowercase) not-in $PUBLIC_EMAIL_DOMAINS }
            | each {|found| $"($file):($l.line): ($found.address) is not a public address of this repo; keep work or private identities in an untracked local file \(git includeIf path\) or in the flake that imports darwinModules.mac" }
        }
        | flatten
    }
    | flatten
}

# _ で始まる workflow は reusable。直接の trigger を持たせない
export def check-reusable-workflows [root: path]: nothing -> list<string> {
    glob $"($root)/.github/workflows/_*.{yaml,yml}"
    | sort
    | each {|file| {file: $file, triggers: (open $file | get -o on | trigger-names)} }
    | where {|it| $it.triggers != [workflow_call] }
    | each {|it| $"($it.file): reusable workflows \(_*.yaml\) must only have 'on: workflow_call', found ($it.triggers | str join ', '); rename it without '_' or drop the other triggers" }
}

def trigger-names []: any -> list<string> {
    match ($in | describe | str replace --regex '<.*' '') {
        record => ($in | columns)
        list => ($in | each {|it| $it | into string })
        string => [$in]
        _ => []
    }
}

# nix-instantiate --parse は a.b = を入れ子の attrset に直し、同じ attrset の定義をまとめ、コメントを落とす
def attr-keys [expr: string]: nothing -> list<string> {
    mut body = $expr
    loop {
        let next = $body | str replace --all --regex '\{[^{}]*\}' '_'
        if $next == $body { break }
        $body = $next
    }
    $body | split row '}' | first | parse --regex r#'(?:^|;)\s*(?<key>[A-Za-z_][\w'-]*) ='# | get key
}

export def defines-home-file [file: path]: nothing -> bool {
    ^nix-instantiate --parse $file
    | str replace --all --regex '"(?:[^"\\]|\\.)*"' '""'
    | split row 'home = {'
    | skip 1
    | any {|rest| 'file' in (attr-keys $rest) }
}

# home.file は programs/ の各モジュールか home/default.nix に置く
export def check-home-files [root: path]: nothing -> list<string> {
    glob $"($root)/nix/**/*.nix"
    | where {|file| not ($file | str contains '/nix/modules/home/programs/') and not ($file ends-with 'nix/modules/home/default.nix') }
    | sort
    | where {|file| defines-home-file $file }
    | each {|file| $"($file): home.file belongs in the program's module under nix/modules/home/programs/" }
}

export def check-flake-updates [root: path]: nothing -> list<string> {
    open --raw ($root | path join flake.lock) | from json | get nodes | update-coverage-errors $in
}

const INSTRUCTION_FILES = [AGENTS.override.md AGENTS.md agents.md CLAUDE.md claude.md .cursorrules]

# Claude Code は AGENTS.md を読まないので、CLAUDE.md を symlink にして同じ指示を渡す。
# 下層の同名ファイルは、この repo で作業するエージェントに自動で読み込まれる
export def check-agent-instructions [root: path, files: list<string>]: nothing -> list<string> {
    let nested = $files
    | where {|file| ($file | path basename) in $INSTRUCTION_FILES and ($file | path dirname) != '' }
    | each {|file| $"($file): agents working in this repo auto-load nested instruction files. Rename it \(e.g. AGENTS.md.tmpl for chezmoi, or point the Nix option at another name\)" }
    let link = $root | path join CLAUDE.md
    let root_link = if not ($root | path join AGENTS.md | path exists) or (($link | path type) == 'symlink' and (^readlink $link | str trim) == 'AGENTS.md') {
        []
    } else {
        ['CLAUDE.md must be a symlink to AGENTS.md so Claude Code loads the same instructions; run ln -sf AGENTS.md CLAUDE.md']
    }
    $nested ++ $root_link
}

def main [] {
    let root = $env.FILE_PWD | path dirname | path dirname
    let tracked = ^git -C $root ls-files | lines
    let violations = [
        (check-docs $root ($tracked | where {|file| $file ends-with '.md' }))
        (check-fish ($root | path join chezmoi/dot_config/private_fish))
        (check-justfile ($root | path join justfile))
        (check-darwin ($root | path join nix/modules/darwin))
        (check-emails $root ($tracked | where {|file| $file != 'flake.lock' }))
        (check-flake-updates $root)
        (check-reusable-workflows $root)
        (check-home-files $root)
        (check-agent-instructions $root $tracked)
    ]
    | flatten
    if ($violations | is-not-empty) {
        error make {msg: ($violations | str join "\n")}
    }
    print 'Agent rule checks passed'
}
