import json
import subprocess
from pathlib import Path


def check(configuration, *, claude):
    # Check the files Home Manager actually emits, including their order and spacing.
    select = """
      hm:
      let
        home = hm.home.homeDirectory;
        files = hm.home.file;
      in
      assert !(hm.programs.codex.settings ? developer_instructions);
      assert !(files ? "${home}/.pi/agent/APPEND_SYSTEM.md");
      assert !(files ? ".claude/rules/claude-code-settings.md");
      {
        codex = files.".codex/AGENTS.md".text;
        pi = files."${home}/.pi/agent/AGENTS.md".text;
        claude = files."${home}/.claude/CLAUDE.md".text or null;
      }
    """
    output = subprocess.check_output(["nix", "eval", "--json", configuration, "--apply", select])
    files = json.loads(output)
    base = Path("agents/AGENTS.base.md").read_text()
    assert base.strip(), "Empty shared instructions"
    assert files["pi"] == base, configuration
    assert files["codex"] == base + "\n" + Path("agents/codex.md").read_text(), configuration
    if claude:
        assert files["claude"] == base + "\n" + Path("agents/claude-code.md").read_text(), configuration
    else:
        assert files["claude"] is None, configuration


check(".#homeConfigurations.suree.config", claude=False)
check(".#darwinConfigurations.ci-mac.config.home-manager.users.runner", claude=True)
