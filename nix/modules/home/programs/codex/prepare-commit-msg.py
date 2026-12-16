import re
import subprocess
import sys
from pathlib import Path

TRAILER = "Co-authored-by: Codex <noreply@openai.com>"
CODEX_TRAILER = re.compile(
    rb"Co-authored-by:\s*Codex(?:\s+[^<]*)?\s*<noreply@openai\.com>\s*",
    re.IGNORECASE,
)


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
    result = subprocess.run(
        ["git", "interpret-trailers", "--no-divider", "--where=end", "--trailer", TRAILER],
        input=body,
        stdout=subprocess.PIPE,
        check=True,
    )
    message.write_bytes(result.stdout)


if __name__ == "__main__":
    main()
