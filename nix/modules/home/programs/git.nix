{ lib, pkgs, ... }:
let
  attribution = "${lib.getExe pkgs.python3} -I ${./prepare-commit-msg.py}";
in
{
  programs.git = {
    enable = true;
    settings = {
      user.name = lib.mkDefault "suree33";
      user.email = lib.mkDefault "d@sur33.com";
      credential = {
        "https://github.com".helper = [
          ""
          "!${pkgs.gh}/bin/gh auth git-credential"
        ];
        "https://gist.github.com".helper = [
          ""
          "!${pkgs.gh}/bin/gh auth git-credential"
        ];
      };

      core.pager = "hunk pager";

      init.defaultBranch = "main";

      merge.conflictStyle = "zdiff3";

      pull.rebase = true;
      push = {
        default = "current";
        autoSetupRemote = true;
      };

      alias = {
        sync = "!git pull && git push";
        co = "checkout";
        b = "branch";
        a = "add";
        cm = "commit -m";
        st = "status -s";
        lg = "log --oneline --decorate --all";
        unstage = "reset HEAD --";
        last = "log -1 HEAD";
        type = "cat-file -t";
        dump = "cat-file -p";
      };

      ghq.root = "~/Documents";

      hook.agent-attribution = {
        event = "prepare-commit-msg";
        command = ''test -z "$PI_SESSION_ID$CODEX_THREAD_ID" || ${attribution}'';
      };
      hook.pi-edited-attribution = {
        event = "commit-msg";
        command = ''test -z "$PI_SESSION_ID" || test "$GIT_EDITOR" = : || ${attribution} --edited'';
      };
    };
  };
}
