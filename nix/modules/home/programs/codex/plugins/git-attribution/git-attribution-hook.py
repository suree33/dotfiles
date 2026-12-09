#!/usr/bin/env python3

from __future__ import annotations

import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path


TRAILER = "Co-authored-by: Codex <noreply@openai.com>"
CODEX_TRAILER = re.compile(
    r"^Co-authored-by:\s*Codex(?:\s+[^<\r\n]*)?\s*<noreply@openai\.com>\s*$",
    re.IGNORECASE,
)


def is_plain_git_commit(arguments: list[str]) -> bool:
    if arguments[:2] != ["git", "commit"]:
        return False
    return not any(
        (argument and all(character in "();<>|&" for character in argument))
        or argument.startswith(("#", "~"))
        or any(character in argument for character in "*?[{}")
        for argument in arguments
    )


def rewrite_commit(command: str) -> str | None:
    if "\n" in command or "$" in command or "`" in command:
        return None
    try:
        lexer = shlex.shlex(command, posix=True, punctuation_chars=True)
        lexer.whitespace_split = True
        lexer.commenters = ""
        arguments = list(lexer)
    except ValueError:
        return None
    if not is_plain_git_commit(arguments):
        return None

    commit_arguments = arguments[2:]
    value_options = {"-m", "--message"}
    no_edit_indices = set()
    has_explicit_message = False
    index = 0
    while index < len(commit_arguments):
        argument = commit_arguments[index]
        if argument == "--" or argument in {"--edit", "-e"}:
            return None
        if argument in value_options or re.fullmatch(r"-[asnvq]+m", argument):
            if (
                index + 1 >= len(commit_arguments)
                or not commit_arguments[index + 1]
                or commit_arguments[index + 1].startswith("-")
            ):
                return None
            has_explicit_message = True
            index += 2
            continue
        if argument.startswith("--message="):
            if not argument.removeprefix("--message="):
                return None
            has_explicit_message = True
        elif argument.startswith("-m"):
            has_explicit_message = True
        elif argument == "--no-edit":
            no_edit_indices.add(index)
        elif not argument.startswith("-"):
            return None
        index += 1

    if no_edit_indices and ("--amend" not in commit_arguments or has_explicit_message):
        return None
    if not has_explicit_message and not no_edit_indices:
        return None

    rewritten_arguments = [
        argument for index, argument in enumerate(commit_arguments) if index not in no_edit_indices
    ]
    rewritten_arguments.extend(["--edit", "--trailer", TRAILER])

    editor = shlex.join([sys.executable, str(Path(__file__).resolve()), "normalize"])
    rewritten = ["git", "-c", f"core.editor={editor}", "commit", *rewritten_arguments]
    return shlex.join(rewritten)


def pre_tool_use() -> None:
    payload = json.load(sys.stdin)
    if payload.get("hook_event_name") != "PreToolUse" or payload.get("tool_name") != "Bash":
        return
    tool_input = payload.get("tool_input")
    command = tool_input.get("command") if isinstance(tool_input, dict) else None
    if not isinstance(command, str):
        return

    rewritten = rewrite_commit(command)
    if rewritten is None:
        return
    json.dump(
        {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "allow",
                "updatedInput": {"command": rewritten},
            }
        },
        sys.stdout,
    )


def normalize_message(message_file: Path) -> None:
    original = message_file.read_text(encoding="utf-8", errors="surrogateescape")
    filtered = "".join(
        line
        for line in original.splitlines(keepends=True)
        if not CODEX_TRAILER.fullmatch(line.rstrip("\r\n"))
    )

    descriptor, temporary_name = tempfile.mkstemp(prefix="codex-commit-msg-", dir=message_file.parent)
    temporary = Path(temporary_name)
    try:
        with os.fdopen(descriptor, "w", encoding="utf-8", errors="surrogateescape") as handle:
            handle.write(filtered)
        temporary.chmod(message_file.stat().st_mode)
        subprocess.run(
            [
                "git",
                "interpret-trailers",
                "--in-place",
                "--where=end",
                "--if-exists=addIfDifferent",
                "--if-missing=add",
                "--trailer",
                TRAILER,
                str(temporary),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        os.replace(temporary, message_file)
    finally:
        temporary.unlink(missing_ok=True)


def self_test() -> None:
    assert rewrite_commit('git commit -m "$MESSAGE"') is None
    assert rewrite_commit("git commit") is None
    assert rewrite_commit("git commit --edit -m test") is None
    assert rewrite_commit("git commit -m test && echo done") is None
    assert rewrite_commit("git commit -m") is None
    assert rewrite_commit("git commit -m --no-edit") is None
    assert rewrite_commit("git commit --allow-empty --no-edit") is None
    assert rewrite_commit("git commit --amend --no-edit -m test") is None
    assert rewrite_commit("git commit -m test -- file.txt") is None
    hashed = rewrite_commit("git commit -m fix#123")
    assert hashed is not None and "fix#123" in hashed
    amended = rewrite_commit("git commit -am test")
    assert amended is not None and "-am test" in amended

    with tempfile.TemporaryDirectory(prefix="codex-git-attribution-") as temporary:
        root = Path(temporary)
        repository = root / "repository"
        repository.mkdir()
        subprocess.run(["git", "init", "-q"], cwd=repository, check=True)
        subprocess.run(["git", "config", "user.name", "Test"], cwd=repository, check=True)
        subprocess.run(["git", "config", "user.email", "test@example.com"], cwd=repository, check=True)
        (repository / "file.txt").write_text("test\n", encoding="utf-8")
        subprocess.run(["git", "add", "file.txt"], cwd=repository, check=True)

        commands = [
            "git commit -m test -m 'Co-authored-by: Alice <alice@example.com>' "
            "-m 'Co-authored-by: Codex GPT-5.6 Sol Ultra <noreply@openai.com>'",
            "git commit --amend --no-edit",
        ]
        for original in commands:
            rewritten = rewrite_commit(original)
            assert rewritten is not None
            subprocess.run(rewritten, cwd=repository, shell=True, check=True, stdout=subprocess.DEVNULL)

        message = subprocess.run(
            ["git", "log", "-1", "--format=%B"],
            cwd=repository,
            check=True,
            capture_output=True,
            text=True,
        ).stdout
        assert "Co-authored-by: Alice <alice@example.com>" in message
        assert message.count(TRAILER) == 1
        assert message.count("<noreply@openai.com>") == 1
        assert "GPT-5.6 Sol Ultra" not in message
    print("ok")


def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode == "hook":
        pre_tool_use()
    elif mode == "normalize" and len(sys.argv) == 3:
        normalize_message(Path(sys.argv[2]))
    elif mode == "self-test":
        self_test()
    else:
        raise SystemExit("usage: git-attribution-hook.py hook|normalize FILE|self-test")


if __name__ == "__main__":
    main()
