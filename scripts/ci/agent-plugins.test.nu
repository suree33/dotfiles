use std/assert

const ROOT = path self ../..

def plugin-entry [file: path, name: string] {
    let marketplace = open $file
    assert equal $marketplace.name 'suree33'
    $marketplace.plugins | where name == $name | first
}

def check-plugin [name: string, expected: list<string>] {
    let plugin = $ROOT | path join plugins $name
    let manifest = open ($plugin | path join plugin.json)
    assert equal ($manifest | get '$schema') 'https://agent-plugins.org/schemas/1.0.0/plugin.schema.json'
    assert equal $manifest.name $name
    assert equal $manifest.description 'suree33/dotfiles/skills'

    # プラグイン直下の AGENTS.md を全セッションに適用するクライアントがある。
    assert not ($plugin | path join AGENTS.md | path exists) $'($name) must not add an always-on rule'

    let codex = plugin-entry .agents/plugins/marketplace.json $name
    assert equal $codex.source.source 'local'
    assert equal ($codex.source.path | path expand) $plugin

    let claude = plugin-entry .claude-plugin/marketplace.json $name
    assert equal ($claude.source | path expand) $plugin
    assert equal $claude.description $manifest.description

    # Agent Plugins 1.0 は skills/ の直下だけを探索する。
    let skills = glob $"($plugin)/skills/*/SKILL.md"
    assert equal ($skills | path dirname | path basename | sort) ($expected | sort)
    for skill in $skills {
        assert equal ($skill | path type) 'file'
        assert equal ($skill | path expand) $skill $'($skill) must ship with the plugin'
    }
}

def check-authoring [] {
    check-plugin skill-authoring [skill-authoring]
    let skill = $ROOT | path join plugins/skill-authoring/skills/skill-authoring
    # 再帰探索するクライアントでも、同梱した 2 つを単独で登録させない。
    assert equal (glob $"($skill)/**/SKILL.md") [($skill | path join SKILL.md)]
    let refs = $skill | path join references
    for source in (open ($refs | path join sources.json)) {
        let name = $source.path | path basename
        let dir = $refs | path join $name
        assert ($source.revision =~ '^[0-9a-f]{40}$')
        assert equal ($dir | path join ($source.license | path basename) | path type) 'file'
        let guide = open --raw ($dir | path join guide.md)
        assert equal ($guide | split row '---' | get 1 | from yaml | get name) $name
    }
    for doc in [SKILL.md references/evaluation.md references/writing-for-agents/guide.md references/writing-for-agents/SKILL-MECHANICS.md] {
        let file = $skill | path join $doc
        for link in (open --raw $file | parse --regex '\]\((?<path>[^):#]+)\)' | get path) {
            let target = $file | path dirname | path join $link | path expand
            assert ($target | str starts-with $"($skill)/")
            assert equal ($target | path type) 'file' $"($doc) must include ($link)"
        }
    }
}

def main [] {
    cd $ROOT
    assert not ('plugin.json' | path exists) 'Keep the repository AGENTS.md outside the plugins'
    check-plugin ask-agents [ask-claude ask-codex]
    check-plugin ja-writing (open scripts/ci/external-skills.yml | get sources.name)
    check-authoring
    print 'Agent plugin checks passed'
}
