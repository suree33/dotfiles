import hashlib
import os
import re
import sqlite3
import subprocess
import sys
from contextlib import closing
from pathlib import Path


def codex_metadata():
    root = os.getenv("CODEX_SQLITE_HOME") or os.getenv("CODEX_HOME") or "~/.codex"
    try:
        database = Path(root).expanduser().absolute() / "state_5.sqlite"
        uri = database.as_uri() + "?mode=ro"
        with closing(sqlite3.connect(uri, uri=True, timeout=0.2)) as db:
            return db.execute(
                "SELECT model, reasoning_effort FROM threads WHERE id = ?",
                (os.getenv("CODEX_THREAD_ID"),),
            ).fetchone() or (None, None)
    except (OSError, RuntimeError, sqlite3.Error):
        return None, None


def coauthor(name, model, effort) -> str:
    if not isinstance(effort, str) or not re.fullmatch(r"[a-z]{1,32}", effort):
        return name
    if not isinstance(model, str) or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}", model):
        return name

    if model.startswith("gpt-"):
        model = "GPT-" + model[4:].replace("-", " ").title()
    label = "XHigh" if effort == "xhigh" else effort.title()
    return f"{name} {model} {label}"


def strip_comments(message: Path) -> bytes:
    scissors = subprocess.check_output(
        ["git", "stripspace", "--comment-lines"],
        input=b"------------------------ >8 ------------------------",
    )
    content = (b"\n" + message.read_bytes()).split(b"\n" + scissors, 1)[0]
    return subprocess.check_output(["git", "stripspace", "--strip-comments"], input=content)


def should_attribute_pi(message: Path, source: list, edited: bool) -> bool:
    if os.getenv("GIT_EDITOR") == ":":
        return bool(source) and source != ["template"]

    template_hash = message.with_name("PI_COMMIT_TEMPLATE")
    if not edited:
        template_hash.unlink(missing_ok=True)
        if source == ["template"]:
            template_hash.write_bytes(hashlib.sha256(strip_comments(message)).digest())
        return False

    content = strip_comments(message)
    if not template_hash.exists():
        return bool(content)
    original = template_hash.read_bytes()
    template_hash.unlink()
    return bool(content) and hashlib.sha256(content).digest() != original


def main():
    edited = sys.argv[1] == "--edited"
    path, *source = sys.argv[2:] if edited else sys.argv[1:]
    message = Path(path)

    replay_markers = ("CHERRY_PICK_HEAD", "rebase-merge", "rebase-apply")
    if any((message.parent / marker).exists() for marker in replay_markers):
        return

    if os.getenv("PI_SESSION_ID"):
        if not should_attribute_pi(message, source, edited):
            return
        name, email = "Pi", "noreply@pi.dev"
        model, effort = os.getenv("PI_MODEL"), os.getenv("PI_REASONING_LEVEL")
    elif os.getenv("CODEX_THREAD_ID") and source in (["message"], ["commit", "HEAD"]):
        name, email = "Codex", "noreply@openai.com"
        model, effort = codex_metadata()
    else:
        return

    own_trailer = re.compile(
        rf"Co-authored-by:\s*{name}(?:\s+[^<]*)?\s*<{re.escape(email)}>\s*".encode(),
        re.IGNORECASE,
    )
    lines = message.read_bytes().splitlines(keepends=True)
    body = b"".join(line for line in lines if not own_trailer.fullmatch(line))
    if not body.strip():
        return
    trailer = f"Co-authored-by: {coauthor(name, model, effort)} <{email}>"
    updated = subprocess.check_output(
        ["git", "interpret-trailers", "--no-divider", "--where=end", "--trailer", trailer],
        input=body,
    )
    message.write_bytes(updated)


if __name__ == "__main__":
    main()
