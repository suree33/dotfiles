import os
import re
import sqlite3
import subprocess
import sys
from contextlib import closing
from pathlib import Path

CODEX_TRAILER = re.compile(
    rb"Co-authored-by:\s*Codex(?:\s+[^<]*)?\s*<noreply@openai\.com>\s*",
    re.IGNORECASE,
)
EFFORTS = {"none", "minimal", "low", "medium", "high", "xhigh", "max", "ultra", "persistent"}


def coauthor() -> str:
    # 設定ファイルの既定値は、このスレッドで選んだモデルと異なることがある。
    root = os.getenv("CODEX_SQLITE_HOME") or os.getenv("CODEX_HOME") or "~/.codex"
    try:
        database = Path(root).expanduser().absolute() / "state_5.sqlite"
        uri = database.as_uri() + "?mode=ro"
        with closing(sqlite3.connect(uri, uri=True, timeout=0.2)) as db:
            row = db.execute(
                "SELECT model, reasoning_effort FROM threads WHERE id = ?",
                (os.getenv("CODEX_THREAD_ID"),),
            ).fetchone()
    except (OSError, RuntimeError, sqlite3.Error):
        return "Codex"

    if not row:
        return "Codex"
    model, effort = row
    if effort not in EFFORTS or not isinstance(model, str):
        return "Codex"
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}", model):
        return "Codex"

    if model.startswith("gpt-"):
        model = "GPT-" + model[4:].replace("-", " ").title()
    label = "XHigh" if effort == "xhigh" else effort.title()
    return f"Codex {model} {label}"


def main():
    message = Path(sys.argv[1])
    source = sys.argv[2:]
    if source not in (["message"], ["commit", "HEAD"]):
        return

    # cherry-pick と rebase でも Git は source に message を渡す。
    markers = ("CHERRY_PICK_HEAD", "rebase-merge", "rebase-apply")
    if any((message.parent / marker).exists() for marker in markers):
        return

    lines = message.read_bytes().splitlines(keepends=True)
    body = b"".join(line for line in lines if not CODEX_TRAILER.fullmatch(line))
    if not body.strip():
        return
    trailer = f"Co-authored-by: {coauthor()} <noreply@openai.com>"
    result = subprocess.run(
        ["git", "interpret-trailers", "--no-divider", "--where=end", "--trailer", trailer],
        input=body,
        stdout=subprocess.PIPE,
        check=True,
    )
    message.write_bytes(result.stdout)


if __name__ == "__main__":
    main()
