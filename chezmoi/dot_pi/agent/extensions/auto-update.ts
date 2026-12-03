// Auto-update pi extensions once per day on pi startup.
// Managed by chezmoi (dotfiles repo). Runtime state and lock files live in
// ~/.pi/agent/.cache/ so they never enter the dotfiles repo.
// @ts-nocheck

import { mkdir, readFile, writeFile } from "node:fs/promises";
import { closeSync, openSync, readFileSync, rmSync, writeSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const STATE_DIR = join(homedir(), ".pi", "agent", ".cache");
const STATE_FILE = join(STATE_DIR, "auto-update-state.json");
const LOCK_FILE = STATE_FILE + ".lock";
const UPDATE_TIMEOUT_MS = 120_000;

// Local calendar day (e.g. "2026-08-05" in JST). The day boundary follows the
// user's local timezone, which is the intuitive "once per day" for them.
function today(): string {
  const d = new Date();
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

function isOffline(): boolean {
  if (process.argv.includes("--offline")) {
    return true;
  }
  const v = (process.env.PI_OFFLINE ?? "").toLowerCase();
  return ["1", "true", "yes"].includes(v);
}

function isAlive(pid: number): boolean {
  try {
    process.kill(pid, 0);
    return true;
  } catch (err) {
    // EPERM means the process exists but belongs to another user.
    return (err as NodeJS.ErrnoException)?.code === "EPERM";
  }
}

// Lock file contains the owner's PID. A lock whose owner is dead is stale and
// can be reclaimed; the lock of a live process is never touched, so the
// stat→rm→open race of an mtime-based scheme is avoided.
function acquireLock(): boolean {
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const fd = openSync(LOCK_FILE, "wx");
      writeSync(fd, String(process.pid));
      closeSync(fd);
      return true;
    } catch {
      // Another pi process holds the lock; reclaim it if the owner is dead.
      try {
        const pid = Number.parseInt(readFileSync(LOCK_FILE, "utf8"), 10);
        if (Number.isInteger(pid) && pid !== process.pid && !isAlive(pid)) {
          rmSync(LOCK_FILE, { force: true });
          continue;
        }
      } catch {}
      return false;
    }
  }
  return false;
}

async function lastRunDay(): Promise<string | null> {
  try {
    const state = JSON.parse(await readFile(STATE_FILE, "utf8"));
    return typeof state?.day === "string" ? state.day : null;
  } catch {
    return null;
  }
}

async function runPiUpdate(pi, ctx): Promise<void> {
  try {
    await mkdir(STATE_DIR, { recursive: true });
  } catch {}
  if (!acquireLock()) {
    return; // another pi process is already updating
  }
  try {
    const options = { timeout: UPDATE_TIMEOUT_MS };
    let result = await pi.exec("pi", ["update", "--extensions"], options);
    // Fallback for launches where `pi` is not on PATH (launchd, GUI, ...).
    // argv[0] is the pi binary itself for a compiled install (e.g. Nix);
    // skip the fallback for npm wrappers where argv[0] is node.
    if (
      result.code !== 0 &&
      process.argv[0] &&
      !process.argv[0].endsWith("node")
    ) {
      result = await pi.exec(process.argv[0], ["update", "--extensions"], options);
    }
    const failed = result.code !== 0 || result.killed;
    await writeFile(
      STATE_FILE,
      JSON.stringify({
        day: today(),
        code: result.code,
        killed: result.killed,
        updatedAt: new Date().toISOString(),
      }),
    );
    if (failed) {
      const reason = result.killed
        ? `timed out after ${UPDATE_TIMEOUT_MS / 1000}s`
        : result.stderr?.trim() || `exited with code ${result.code}`;
      throw new Error(reason);
    }
  } catch (err) {
    try {
      if (ctx?.hasUI) {
        ctx.ui.notify(`Extension auto-update failed: ${err?.message ?? err}`, "error");
      }
    } catch {}
  } finally {
    // Remove the lock only if we still own it.
    try {
      if (readFileSync(LOCK_FILE, "utf8").trim() === String(process.pid)) {
        rmSync(LOCK_FILE, { force: true });
      }
    } catch {}
  }
}

export default function (pi): void {
  pi.on("session_start", async (event, ctx) => {
    // Only on actual process startup, not on /reload, /new, /resume, /fork.
    if (event?.reason !== "startup") {
      return;
    }
    if (isOffline()) {
      return;
    }
    if ((await lastRunDay()) === today()) {
      return;
    }
    // Fire and forget: never block startup on a network update.
    void runPiUpdate(pi, ctx);
  });
}
