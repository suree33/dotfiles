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
