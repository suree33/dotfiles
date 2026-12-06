use std/assert
use agent-rules.nu [
    check-agent-instructions
    check-home-files
    check-reusable-workflows
    check-darwin
    check-emails
    check-docs
    check-fish
    check-fish-bashisms
    check-fish-behavior
    check-fish-functions
    check-fish-interactive
    check-fish-path
    check-fish-syntax
    check-justfile
]

def write [file: path, content: string] {
    mkdir ($file | path dirname)
    $content | save --force --raw $file
}

def expect-clean [violations: list<string>] {
    assert ($violations | is-empty)
}

def expect-fail [violations: list<string>, needle: string] {
    assert (not ($violations | is-empty))
    assert ($violations | any {|violation| $violation | str contains $needle })
}

def with-fixture [test: closure] {
    let root = (mktemp -d)
    try {
        do $test $root
    } catch {|err|
        rm -rf $root | ignore
        error make $err
    }
    rm -rf $root | ignore
}

def test-fish [] {
    with-fixture {|root|
        write ($root | path join config.fish) "set -gx EDITOR nvim\n\nif status is-interactive\n    abbr -a lg lazygit\nend\n\nfish_add_path \"$HOME/.local/bin\"\n"
        write ($root | path join conf.d/env.fish) "set -gx PAGER less\n"
        write ($root | path join functions/hello.fish) "function hello\n    echo hi\nend\n"

        expect-clean (check-fish $root)

        # 1a: fish cannot parse one file
        write ($root | path join conf.d/syntax.fish) "if true\n"
        expect-fail (check-fish-syntax $root) 'fish --no-execute'
        rm -f ($root | path join conf.d/syntax.fish)

        # 1b: function file defines a different name
        write ($root | path join functions/wrong.fish) "function other\nend\n"
        expect-fail (check-fish-functions $root) "must define 'function wrong'"
        rm -f ($root | path join functions/wrong.fish)

        # 1b: function file defines nothing
        write ($root | path join functions/nofunc.fish) "echo nothing\n"
        expect-fail (check-fish-functions $root) "must define 'function nofunc'"
        rm -f ($root | path join functions/nofunc.fish)

        # 1c: bash-style PATH assignment
        write ($root | path join conf.d/path.fish) "set -gx PATH /usr/bin $PATH\n"
        expect-fail (check-fish-path $root) 'use fish_add_path'
        rm -f ($root | path join conf.d/path.fish)

        # 1d: abbreviation outside an interactive guard
        write ($root | path join conf.d/interactive.fish) "abbr -a dc docker compose\n"
        expect-fail (check-fish-interactive $root) 'status is-interactive'
        rm -f ($root | path join conf.d/interactive.fish)

        # 1e: bash-isms
        write ($root | path join conf.d/bash.fish) "export FOO=bar\n[[ -n $FOO ]]\n"
        expect-fail (check-fish-bashisms $root) "'export' is bash syntax"
        expect-fail (check-fish-bashisms $root) "'[[' is bash syntax"
        rm -f ($root | path join conf.d/bash.fish)

        # 1f: startup prints output
        write ($root | path join conf.d/noise.fish) "echo startup noise\n"
        expect-fail (check-fish-behavior $root) 'wrote to stdout'
        rm -f ($root | path join conf.d/noise.fish)

        # 1f: cleanup restores a clean run
        expect-clean (check-fish-behavior $root)
    }
}

def test-docs [] {
    with-fixture {|root|
        write ($root | path join justfile) "# Build\nbuild:\n  true\n"
        write ($root | path join nix/modules/home/default.nix) "{ }\n"
        write ($root | path join README.md) "# Test\n\nRun `just build` and see `nix/modules/home/default.nix`.\n\n```sh\njust build\n```\n"
        expect-clean (check-docs $root ['README.md'])

        write ($root | path join README.md) "# Test\n\nRun `just deploy` and see `docs/missing.md`.\n\n```sh\njust nope\n```\n"
        let violations = (check-docs $root ['README.md'])
        expect-fail $violations "just recipe 'deploy' does not exist"
        expect-fail $violations "just recipe 'nope' does not exist"
        expect-fail $violations 'docs/missing.md does not exist'
        assert ($violations | any {|violation| $violation | str contains 'README.md:3' })
    }
}

def test-justfile [] {
    with-fixture {|root|
        let justfile = ($root | path join justfile)
        write $justfile "# Build\nbuild:\n  true\n\n[private]\nhidden:\n  true\n"
        expect-clean (check-justfile $justfile)

        write $justfile "# Build\nbuild:\n  true\n\n[private]\nhidden:\n  true\n\nnodoc:\n  true\n"
        expect-fail (check-justfile $justfile) "recipe 'nodoc' has no doc comment"
    }
}

def test-darwin [] {
    with-fixture {|root|
        write ($root | path join default.nix) "{ pkgs, config, ... }:\n{\n  users.users.${config.system.primaryUser}.shell = pkgs.fish;\n}\n"
        expect-clean (check-darwin $root)

        write ($root | path join system.nix) "{\n  homeDirectory = \"/Users/example\";\n}\n"
        expect-fail (check-darwin $root) 'the consuming flake sets user and host'
    }
}

def test-emails [] {
    with-fixture {|root|
        write ($root | path join home.nix) "user.email = \"d@sur33.com\";\n"
        expect-clean (check-emails $root ['home.nix'])

        let work = (['someone' 'corp.co.jp'] | str join '@')
        write ($root | path join work.nix) $"contents.user.email = \"($work)\";\n"
        expect-fail (check-emails $root ['work.nix']) $"($work) is not a public address"
    }
}

def test-agent-instructions [] {
    with-fixture {|root|
        expect-clean (check-agent-instructions $root [])
        write ($root | path join AGENTS.md) "- rule\n"
        expect-fail (check-agent-instructions $root [AGENTS.md]) 'CLAUDE.md must be a symlink to AGENTS.md'
        write ($root | path join CLAUDE.md) "- rule\n"
        expect-fail (check-agent-instructions $root [AGENTS.md CLAUDE.md]) 'CLAUDE.md must be a symlink to AGENTS.md'
        rm ($root | path join CLAUDE.md)
        ^ln -s AGENTS.md ($root | path join CLAUDE.md)
        expect-clean (check-agent-instructions $root [AGENTS.md CLAUDE.md chezmoi/dot_pi/agent/AGENTS.md.tmpl])
        expect-fail (check-agent-instructions $root [AGENTS.md CLAUDE.md chezmoi/dot_pi/agent/AGENTS.md]) 'chezmoi/dot_pi/agent/AGENTS.md: agents working in this repo auto-load'
        expect-fail (check-agent-instructions $root [AGENTS.md CLAUDE.md x/.cursorrules]) 'x/.cursorrules: agents working'
    }
}

def test-reusable-workflows [] {
    with-fixture {|root|
        write ($root | path join .github/workflows/_ok.yaml) "on:\n  workflow_call:\n    inputs: {}\njobs: {}\n"
        expect-clean (check-reusable-workflows $root)
        write ($root | path join .github/workflows/_scalar.yaml) "on: workflow_call\njobs: {}\n"
        expect-clean (check-reusable-workflows $root)
        write ($root | path join .github/workflows/_list.yaml) "on: [workflow_call, push]\njobs: {}\n"
        expect-fail (check-reusable-workflows $root) "_list.yaml: reusable workflows"
        rm ($root | path join .github/workflows/_list.yaml)
        write ($root | path join .github/workflows/_bad.yaml) "on:\n  workflow_call:\n  push:\njobs: {}\n"
        expect-fail (check-reusable-workflows $root) "must only have 'on: workflow_call'"
    }
}

def test-home-files [] {
    with-fixture {|root|
        write ($root | path join nix/modules/home/programs/x/default.nix) "{ home.file.\".x\".text = \"\"; }\n"
        expect-clean (check-home-files $root)
        write ($root | path join nix/modules/linux/strings.nix) "{ pkgs, ... }:\n{\n  description = \"home.file = { } goes in programs\";\n  home = {\n    packages = [ pkgs.hello ];\n    sessionVariables.A = \"}\";\n  };\n}\n"
        expect-clean (check-home-files $root)
        write ($root | path join nix/modules/linux/dotted.nix) "{\n  home.file.\".y\".text = \"\";\n}\n"
        expect-fail (check-home-files $root) 'dotted.nix: home.file belongs'
        rm ($root | path join nix/modules/linux/dotted.nix)
        write ($root | path join nix/modules/linux/nested.nix) "{\n  home = {\n    username = \"u\";\n    file = { \".y\".text = \"\"; };\n  };\n}\n"
        expect-fail (check-home-files $root) 'nested.nix: home.file belongs'
    }
}

def main [] {
    test-fish
    test-docs
    test-justfile
    test-darwin
    test-emails
    test-agent-instructions
    test-reusable-workflows
    test-home-files
    print 'Agent rule regression checks passed'
}
