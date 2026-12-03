#!/bin/sh
# herdr popup helper.
#   nvim-open.sh          -> open the focused pane's cwd in nvim
#   nvim-open.sh clip     -> open the file path in the clipboard ("f", "f:12", "f:12:5")
cd "${HERDR_ACTIVE_PANE_CWD:-$PWD}" || exit 1
[ "$1" = clip ] || exec nvim .

clip_read() {
  if command -v pbpaste >/dev/null 2>&1; then pbpaste
  elif [ -n "$WAYLAND_DISPLAY" ] && command -v wl-paste >/dev/null 2>&1; then wl-paste -n
  elif command -v xclip >/dev/null 2>&1; then xclip -o -selection clipboard
  elif command -v xsel >/dev/null 2>&1; then xsel -b -o
  else
    echo "no clipboard tool found (apt install xclip, or wl-clipboard on Wayland)" >&2
    return 1
  fi
}

raw=$(clip_read) || { sleep 3; exit 1; }
sel=$(printf '%s' "$raw" | head -1 | tr -d '\r' | sed 's/^[[:space:]"'\'']*//; s/[[:space:]",'\'']*$//')
[ -n "$sel" ] || { echo "clipboard is empty" >&2; sleep 2; exit 1; }

file=${sel%%:*}
line=$(printf '%s' "${sel#"$file"}" | sed 's/^://; s/:.*//')
[ -e "$file" ] || { printf 'not found: %s\n' "$file" >&2; sleep 2; exit 1; }

case $line in
  ''|*[!0-9]*) exec nvim "$file" ;;
  *)           exec nvim "+$line" "$file" ;;
esac
