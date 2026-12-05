# Agent 向けの散文ルールを機械的に検査する。

const INTERACTIVE_FIX = "guard it with 'if status is-interactive' or 'status is-interactive; or return'"
const DARWIN_FIX = "the consuming flake sets user and host names; remove it from nix/modules/darwin"

def fish-files [root: path]: nothing -> list<path> {
    glob $"($root)/**/*.fish" | sort
}

def source-lines [file: path]: nothing -> list<string> {
    open --raw $file | lines
}

def code-of [line: string]: nothing -> string {
    $line | str replace --all --regex '#.*$' '' | str trim
}

def fail-message [violations: list<string>]: nothing -> nothing {
    if not ($violations | is-empty) {
        error make {msg: ($violations | str join "\n")}
    }
}

export def check-fish-syntax [root: path]: nothing -> list<string> {
    mut violations = []
    for file in (fish-files $root) {
        let result = (^fish --no-execute $file | complete)
        if $result.exit_code != 0 {
            $violations = ($violations | append $"($file): fish cannot parse this file; fix the syntax [fish --no-execute ($file)]:\n($result.stderr | str trim)")
        }
    }
    $violations
}

export def check-fish-functions [root: path]: nothing -> list<string> {
    mut violations = []
    for file in (glob $"($root)/functions/*.fish" | sort) {
        let name = ($file | path parse | get stem)
        let defined = (source-lines $file | any {|line|
            let found = ($line | parse --regex '^\s*function\s+(?<name>[^\s]+)')
            if ($found | is-empty) { false } else { (($found | get 0.name) == $name) }
        })
        if not $defined {
            $violations = ($violations | append $"($file): functions/($name).fish must define 'function ($name)'; rename the file or define the function")
        }
    }
    $violations
}

export def check-fish-path [root: path]: nothing -> list<string> {
    mut violations = []
    for file in (fish-files $root) {
        for row in (source-lines $file | enumerate) {
            let code = (code-of $row.item)
            if ($code =~ '^set\s') and ($code =~ '\bPATH\b') {
                $violations = ($violations | append $"($file):($row.index + 1): set ... PATH is not fish style; use fish_add_path")
            }
        }
    }
    $violations
}

export def check-fish-interactive [root: path]: nothing -> list<string> {
    mut violations = []
    let files = ([($root | path join config.fish)] | append (glob $"($root)/conf.d/*.fish" | sort))
    for file in $files {
        if not ($file | path exists) { continue }
        mut seen = false
        for row in (source-lines $file | enumerate) {
            let code = (code-of $row.item)
            if ($code | str contains 'status is-interactive') { $seen = true }
            if ($code =~ '^(abbr|bind)(\s|$)') and (not $seen) {
                $violations = ($violations | append $"($file):($row.index + 1): interactive-only '(($code | split row ' ' | first))' runs before 'status is-interactive'; ($INTERACTIVE_FIX)")
            }
        }
    }
    $violations
}

export def check-fish-bashisms [root: path]: nothing -> list<string> {
    mut violations = []
    for file in (fish-files $root) {
        for row in (source-lines $file | enumerate) {
            let code = (code-of $row.item)
            if ($code | str contains 'export ') {
                $violations = ($violations | append $"($file):($row.index + 1): 'export' is bash syntax; use 'set -gx'")
            }
            if ($code | str contains '[[') {
                $violations = ($violations | append $"($file):($row.index + 1): '[[' is bash syntax; use 'test' or 'string match'")
            }
        }
    }
    $violations
}

def fish-bin-dir []: nothing -> string {
    which fish | get 0.path | path dirname
}

def coreutils-bin-dir []: nothing -> string {
    which cat | get 0.path | path dirname
}

def startup-result [command: list<string>, home: path, xdg: path]: nothing -> record {
    let path = [(fish-bin-dir) (coreutils-bin-dir)] | str join (char esep)
    with-env {HOME: ($home | into string), XDG_CONFIG_HOME: ($xdg | into string), PATH: $path} {
        ^fish ...$command | complete
    }
}

def startup-violation [label: string, result: record]: nothing -> list<string> {
    mut violations = []
    if $result.exit_code != 0 {
        $violations = ($violations | append $"fish ($label) startup exited with ($result.exit_code); make every startup file succeed")
    }
    if ($result.stdout | str trim) != '' {
        $violations = ($violations | append $"fish ($label) startup wrote to stdout; keep startup silent:\n($result.stdout | str trim)")
    }
    if ($result.stderr | str trim) != '' {
        $violations = ($violations | append $"fish ($label) startup wrote to stderr; guard optional tools and silence failures:\n($result.stderr | str trim)")
    }
    $violations
}

export def check-fish-behavior [root: path]: nothing -> list<string> {
    let tmp = (mktemp -d)
    let violations = (try {
        let xdg = ($tmp | path join xdg)
        let home = ($tmp | path join home)
        mkdir $xdg $home
        cp -r $root ($xdg | path join fish)
        let non_interactive = (startup-result ['-c' 'status is-interactive; and exit 1; exit 0'] $home $xdg)
        let interactive = (startup-result ['-i' '-c' 'status is-interactive; or exit 1'] $home $xdg)
        (startup-violation 'non-interactive' $non_interactive) ++ (startup-violation 'interactive' $interactive)
    } catch {|err|
        rm -rf $tmp | ignore
        error make $err
    })
    rm -rf $tmp | ignore
    $violations
}

export def check-fish [root: path]: nothing -> list<string> {
    let violations = (
        (check-fish-syntax $root) ++ (check-fish-functions $root) ++ (check-fish-path $root) ++ (check-fish-interactive $root) ++ (check-fish-bashisms $root) ++ (check-fish-behavior $root)
    )
    $violations
}

def just-names [justfile: path]: nothing -> list<string> {
    let dump = (^just --justfile $justfile --dump --dump-format json | from json)
    ($dump.recipes | columns) ++ ($dump.aliases | columns)
}

def code-spans [line: string]: nothing -> list<string> {
    $line | parse --regex '`(?<code>[^`]+)`' | get code
}

def is-path-token [token: string]: nothing -> bool {
    if ($token | str contains '<') or ($token | str contains '{') or ($token | str contains '*') or ($token | str contains '$') {
        return false
    }
    let prefixes = ['nix/' 'scripts/' 'chezmoi/' '.github/' 'docs/']
    ($token in ['flake.nix' 'justfile']) or ($prefixes | any {|prefix| $token | str starts-with $prefix })
}

def trim-token [token: string]: nothing -> string {
    $token | str replace --all --regex '^[(\[{]+' '' | str replace --all --regex '[)\].,;:}]+$' ''
}

export def check-docs [root: path, files: list<string>]: nothing -> list<string> {
    let recipes = (just-names ($root | path join justfile))
    mut violations = []
    for file in $files {
        mut in_fence = false
        for row in (source-lines ($root | path join $file) | enumerate) {
            let line = $row.item
            if ($line | str trim | str starts-with '```') {
                $in_fence = (not $in_fence)
                continue
            }
            let text = if $in_fence { $line } else { code-spans $line | str join ' ' }
            for found in ($text | parse --regex '\bjust\s+(?<recipe>[A-Za-z0-9_.-]+)') {
                if ($found.recipe not-in $recipes) {
                    $violations = ($violations | append $"($file):($row.index + 1): just recipe '($found.recipe)' does not exist; fix the name or add the recipe")
                }
            }
            if not $in_fence {
                for span in (code-spans $line) {
                    for raw in ($span | split row ' ') {
                        let token = (trim-token $raw)
                        if (is-path-token $token) and (not (($root | path join $token) | path exists)) {
                            $violations = ($violations | append $"($file):($row.index + 1): ($token) does not exist; update the path")
                        }
                    }
                }
            }
        }
    }
    $violations
}

export def check-justfile [justfile: path]: nothing -> list<string> {
    let dump = (^just --justfile $justfile --dump --dump-format json | from json)
    $dump.recipes
        | transpose name recipe
        | where {|row| (not $row.recipe.private) and (($row.recipe.doc? | default '' | str trim) == '') }
        | each {|row| $"($justfile): recipe '($row.name)' has no doc comment; add a '# ...' line above it"}
}

export def check-darwin [root: path]: nothing -> list<string> {
    mut violations = []
    let pattern = '(/Users/|homeDirectory|home\.username|hostName|HostName|computerName|\bprimaryUser\s*=)'
    for file in (glob $"($root)/**/*" | where {|path| ($path | path type) == 'file' } | sort) {
        for row in (source-lines $file | enumerate) {
            if ($row.item =~ $pattern) {
                $violations = ($violations | append $"($file):($row.index + 1): hard-coded user or host setting; ($DARWIN_FIX)")
            }
        }
    }
    $violations
}

const PUBLIC_EMAIL_DOMAINS = ['sur33.com' 'users.noreply.github.com' 'openai.com' 'example.com' 'example.invalid']

export def check-emails [root: path, files: list<string>]: nothing -> list<string> {
    mut violations = []
    for file in $files {
        let full = ($root | path join $file)
        if (($full | path type) != 'file') { continue }
        for row in (open --raw $full | decode utf-8 | lines | enumerate) {
            for found in ($row.item | parse --regex '(?<address>[A-Za-z0-9._%+-]+@(?<domain>[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}))') {
                if ($found.domain | str lowercase) not-in $PUBLIC_EMAIL_DOMAINS {
                    $violations = ($violations | append $"($file):($row.index + 1): ($found.address) is not a public address of this repo; keep work or private identities in an untracked local file \(git includeIf path\) or in the flake that imports darwinModules.mac")
                }
            }
        }
    }
    $violations
}

def main [] {
    let root = ($env.FILE_PWD | path dirname | path dirname)
    let violations = (
        (check-docs $root (git -C $root ls-files '*.md' | lines | where {|line| $line != '' })) ++ (check-fish ($root | path join chezmoi/dot_config/private_fish)) ++ (check-justfile ($root | path join justfile)) ++ (check-darwin ($root | path join nix/modules/darwin)) ++ (check-emails $root (git -C $root ls-files | lines | where {|line| $line != '' and $line != 'flake.lock' }))
    )
    fail-message $violations
    print 'Agent rule checks passed'
}
