// Spotify mini player for Threadbear's Spotify panel: a page plus a tiny API over the desktop app's AppleScript.
// Run by launchd (see ../default.nix); listens on loopback only.
import { createServer } from "node:http";
import { readFileSync } from "node:fs";
import { execFile } from "node:child_process";

const PORT = 6431;
const page = new URL("./index.html", import.meta.url);
const SEP = "\u001f"; // unit separator: never in a track name, unlike tab
const NOW = `if application "Spotify" is running then tell application "Spotify"
  if player state is stopped then return "stopped"
  set s to ASCII character 31
  return (player state as text) & s & (name of current track) & s & (artist of current track) & s & (album of current track) & s & (artwork url of current track) & s & (player position as text) & s & (duration of current track as text)
end tell`;

const osa = (script) => new Promise((resolve, reject) =>
  execFile("osascript", ["-e", script], { timeout: 5000 }, (err, out) => (err ? reject(err) : resolve(out.trim()))));

async function now() {
  const out = await osa(NOW);
  if (!out) return { state: "closed" };
  if (out === "stopped") return { state: "stopped" };
  const [state, name, artist, album, artwork, position, duration] = out.split(SEP);
  // AppleScript may print the position with a comma decimal under some locales.
  return { state, name, artist, album, artwork, position: Number(position.replace(",", ".")), duration: Number(duration) / 1000 };
}

createServer(async (req, res) => {
  // Loopback names only: stops DNS-rebinding pages from reading or driving this.
  if (!/^(127\.0\.0\.1|localhost):\d+$/.test(req.headers.host ?? "")) return res.writeHead(403).end();
  const send = (code, body, type = "application/json") =>
    res.writeHead(code, { "content-type": type, "cache-control": "no-store" }).end(typeof body === "string" ? body : JSON.stringify(body));
  try {
    if (req.method === "GET" && req.url === "/") return send(200, readFileSync(page, "utf8"), "text/html; charset=utf-8");
    if (req.method === "GET" && req.url === "/now") return send(200, await now());
    if (req.method === "POST" && req.url === "/open") {
      // A custom header forces a CORS preflight, which this server never answers, so other sites can't trigger it.
      if (req.headers["x-spotify-player"] !== "1") return send(403, { error: "missing header" });
      await new Promise((resolve, reject) => execFile("open", ["-a", "Spotify"], (err) => (err ? reject(err) : resolve())));
      return send(200, { ok: true });
    }
    send(404, { error: "not found" });
  } catch (err) {
    send(500, { error: String(err.message ?? err) });
  }
}).listen(PORT, "127.0.0.1", () => console.log(`spotify-player on http://127.0.0.1:${PORT}/`));
