#!/usr/bin/env python3

import json
import os
import re
import shlex
import sqlite3
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import TypedDict


class BashToolInput(TypedDict):
    command: str


class PreToolUsePayload(TypedDict):
    session_id: str
    hook_event_name: str
    model: str
    tool_name: str
    tool_input: BashToolInput


CODEX_TRAILER = re.compile(
    r"^Co-authored-by:\s*Codex(?:\s+[^<\r\n]*)?\s*<noreply@openai\.com>\s*$",
    re.IGNORECASE,
)
THREAD_ID = re.compile(
    r"^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-"
    r"[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"
)
MODEL_SLUG = re.compile(r"^[A-Za-z0-9._-]{1,64}$")
EFFORT_LABELS = {
    "none": "None",
    "minimal": "Minimal",
    "low": "Low",
    "medium": "Medium",
    "high": "High",
    "xhigh": "XHigh",
    "max": "Max",
    "ultra": "Ultra",
}


def state_database() -> Path:
    root = os.environ.get("CODEX_SQLITE_HOME") or os.environ.get("CODEX_HOME")
    return Path(root).expanduser() / "state_5.sqlite" if root else Path.home() / ".codex/state_5.sqlite"


def thread_settings(payload_session_id: object = None) -> tuple[str | None, str | None]:
    thread_id = os.environ.get("CODEX_THREAD_ID", "")
    if not THREAD_ID.fullmatch(thread_id) and isinstance(payload_session_id, str):
        thread_id = payload_session_id
    if not THREAD_ID.fullmatch(thread_id):
        return None, None

    database = state_database()
    if not database.is_file():
        return None, None

    try:
        connection = sqlite3.connect(f"file:{database}?mode=ro", uri=True, timeout=1)
        try:
            row = connection.execute(
                "SELECT model, reasoning_effort FROM threads WHERE id = ? LIMIT 1",
                (thread_id,),
            ).fetchone()
        finally:
            connection.close()
    except sqlite3.Error:
        return None, None

    if not row:
        return None, None
    return row[0], row[1]


def model_label(slug: str | None) -> str | None:
    if not slug or not MODEL_SLUG.fullmatch(slug):
        return None

    match = re.fullmatch(r"gpt-(.+)-(sol|terra|luna)", slug, re.IGNORECASE)
    if match:
        return f"GPT-{match.group(1)} {match.group(2).title()}"
    if slug.lower().startswith("gpt-"):
        return f"GPT-{slug[4:]}"
    return slug


def coauthor(payload_model: object = None, payload_session_id: object = None) -> str:
    stored_model, effort = thread_settings(payload_session_id)
    model = payload_model if isinstance(payload_model, str) else stored_model
    label = model_label(model)
    effort_label = EFFORT_LABELS.get(effort or "")
    if label and effort_label:
        return f"Codex {label} {effort_label}"
    return "Codex"


def is_plain_git_commit(arguments: list[str]) -> bool:
    if arguments[:2] != ["git", "commit"]:
        return False
    return not any(
        (argument and all(character in "();<>|&" for character in argument))
        or argument.startswith(("#", "~"))
        or any(character in argument for character in "*?[{}")
        for argument in arguments
    )


def rewrite_commit(command: str, trailer: str) -> str | None:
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
        elif argument.startswith("-m") and argument != "-m":
            if not argument[2:]:
                return None
            has_explicit_message = True
        elif argument == "--no-edit":
            no_edit_indices.add(index)
        elif not argument.startswith("-"):
            return None
        index += 1

    if no_edit_indices and ("--amend" not in commit_arguments or has_explicit_message):
        return None
    amend_without_edit = "--amend" in commit_arguments and bool(no_edit_indices)
    if not has_explicit_message and not amend_without_edit:
        return None

    rewritten_arguments = [
        argument for index, argument in enumerate(commit_arguments) if index not in no_edit_indices
    ]
    rewritten_arguments.extend(["--edit", "--trailer", trailer])

    editor = shlex.join([sys.executable, str(Path(__file__).resolve()), "normalize", trailer])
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

    trailer = (
        f"Co-authored-by: {coauthor(payload.get('model'), payload.get('session_id'))} "
        "<noreply@openai.com>"
    )
    rewritten = rewrite_commit(command, trailer)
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


def normalize_message(trailer: str, message_file: Path) -> None:
    if not CODEX_TRAILER.fullmatch(trailer) or "\n" in trailer or not message_file.is_file():
        raise ValueError("invalid Codex trailer or commit message path")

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
                trailer,
                str(temporary),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        os.replace(temporary, message_file)
    finally:
        temporary.unlink(missing_ok=True)


def run_hook(payload: PreToolUsePayload, environment: dict[str, str]) -> str:
    previous = os.environ.copy()
    try:
        os.environ.clear()
        os.environ.update(environment)
        command = payload["tool_input"]["command"]
        trailer = (
            f"Co-authored-by: {coauthor(payload.get('model'), payload.get('session_id'))} "
            "<noreply@openai.com>"
        )
        rewritten = rewrite_commit(command, trailer)
        if rewritten is None:
            raise AssertionError("self-test command was not rewritten")
        return rewritten
    finally:
        os.environ.clear()
        os.environ.update(previous)


def self_test() -> None:
    thread_id = "01234567-89ab-cdef-0123-456789abcdef"
    trailer = "Co-authored-by: Codex GPT-5.6 Sol Ultra <noreply@openai.com>"
    assert rewrite_commit('git commit -m "$MESSAGE"', trailer) is None
    assert rewrite_commit("git commit", trailer) is None
    assert rewrite_commit("git commit --edit -m test", trailer) is None
    assert rewrite_commit("git commit -m test && echo done", trailer) is None
    assert rewrite_commit("git commit -m", trailer) is None
    assert rewrite_commit("git commit -m --no-edit", trailer) is None
    assert rewrite_commit("git commit --allow-empty --no-edit", trailer) is None
    assert rewrite_commit("git commit --amend --no-edit -m test", trailer) is None
    assert rewrite_commit("git commit -m test -- file.txt", trailer) is None
    hashed = rewrite_commit("git commit -m fix#123", trailer)
    assert hashed is not None and "fix#123" in hashed
    amended = rewrite_commit("git commit -am test", trailer)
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

        database = root / "state_5.sqlite"
        connection = sqlite3.connect(database)
        connection.execute(
            "CREATE TABLE threads (id TEXT PRIMARY KEY, model TEXT, reasoning_effort TEXT)"
        )
        connection.execute(
            "INSERT INTO threads VALUES (?, ?, ?)",
            (thread_id, "gpt-5.6-sol", "ultra"),
        )
        connection.commit()
        connection.close()

        environment = os.environ.copy()
        environment.update({"CODEX_SQLITE_HOME": str(root), "CODEX_THREAD_ID": thread_id})
        payload: PreToolUsePayload = {
            "session_id": thread_id,
            "hook_event_name": "PreToolUse",
            "model": "gpt-5.6-sol",
            "tool_name": "Bash",
            "tool_input": {
                "command": "git commit -m test -m 'Co-authored-by: Alice <alice@example.com>' -m 'Co-authored-by: Codex <noreply@openai.com>'"
            },
        }
        command = run_hook(payload, environment)
        subprocess.run(
            command,
            cwd=repository,
            env=environment,
            shell=True,
            check=True,
            stdout=subprocess.DEVNULL,
        )

        connection = sqlite3.connect(database)
        connection.execute(
            "UPDATE threads SET model = ?, reasoning_effort = ? WHERE id = ?",
            ("gpt-5.6-luna", "max", thread_id),
        )
        connection.commit()
        connection.close()
        payload["model"] = "gpt-5.6-luna"
        payload["tool_input"] = {"command": "git commit --amend --no-edit"}
        command = run_hook(payload, environment)
        subprocess.run(
            command,
            cwd=repository,
            env=environment,
            shell=True,
            check=True,
            stdout=subprocess.DEVNULL,
        )

        message = subprocess.run(
            ["git", "log", "-1", "--format=%B"],
            cwd=repository,
            check=True,
            capture_output=True,
            text=True,
        ).stdout
        expected = "Co-authored-by: Codex GPT-5.6 Luna Max <noreply@openai.com>"
        assert "Co-authored-by: Alice <alice@example.com>" in message
        assert message.count(expected) == 1
        assert message.count("<noreply@openai.com>") == 1
        assert "GPT-5.6 Sol Ultra" not in message
    print("ok")


def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode == "hook":
        pre_tool_use()
    elif mode == "normalize" and len(sys.argv) == 4:
        normalize_message(sys.argv[2], Path(sys.argv[3]))
    elif mode == "self-test":
        self_test()
    else:
        raise SystemExit("usage: git-attribution-hook.py hook|normalize TRAILER FILE|self-test")


if __name__ == "__main__":
    main()
