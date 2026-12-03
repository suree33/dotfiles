// Spotify mini player: a page served by player/server.mjs, kept running by launchd (see default.nix).
// The summary reads the same server with fetch rather than running osascript here: a command in a patch
// makes Ask and Auto threads ask before every file edit, as Threadbear can't follow what it loads.
export default {
  icon: "music.note",
  panels: [{
    title: "Spotify",
    url: "http://127.0.0.1:6431/",
    summary: async () => {
      const n = await (await fetch("http://127.0.0.1:6431/now")).json();
      if (n.state !== "playing" && n.state !== "paused") return undefined;
      return `${n.state === "playing" ? "▶" : "⏸"} ${n.name} — ${n.artist}`;
    },
  }],
};
