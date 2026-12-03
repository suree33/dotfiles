#!/bin/sh
# ponytail: Spotify only; add other players when needed
command -v osascript >/dev/null 2>&1 || exit 0
exec osascript -e 'if application "Spotify" is running then tell application "Spotify" to if player state is playing then return "♫ " & name of current track & " — " & artist of current track' 2>>/tmp/np.err
