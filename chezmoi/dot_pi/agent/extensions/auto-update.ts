import { mkdir, readFile, writeFile } from "node:fs/promises";
import { closeSync, openSync, readFileSync, rmSync, writeSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

const STATE_DIR = join(homedir(), ".pi", "agent", ".cache");
const STATE_FILE = join(STATE_DIR, "auto-update-state.json");
const LOCK_FILE = STATE_FILE + ".lock";
const UPDATE_TIMEOUT_MS = 120_000;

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

function resolvePiExecutable(): string | null {
  const executable = process.argv[0];
  if (!executable || executable.endsWith("node")) {
    return null;
  }
  return executable;
}

function reclaimLockIfOwnerDead(): boolean {
  try {
    const pid = Number.parseInt(readFileSync(LOCK_FILE, "utf8"), 10);
    if (Number.isInteger(pid) && pid !== process.pid && !isAlive(pid)) {
      rmSync(LOCK_FILE, { force: true });
      return true;
    }
  } catch {}
  return false;
}

function acquirePidLock(): boolean {
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const fd = openSync(LOCK_FILE, "wx");
      writeSync(fd, String(process.pid));
      closeSync(fd);
      return true;
    } catch {
      if (!reclaimLockIfOwnerDead()) {
        return false;
      }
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

async function runPiUpdate(pi: ExtensionAPI, ctx: ExtensionContext): Promise<void> {
  try {
    await mkdir(STATE_DIR, { recursive: true });
  } catch {}
  if (!acquirePidLock()) {
    return;
  }
  try {
    const options = { timeout: UPDATE_TIMEOUT_MS };
    let result = await pi.exec("pi", ["update", "--extensions"], options);
    if (result.code !== 0) {
      const fallbackExecutable = resolvePiExecutable();
      if (fallbackExecutable) {
        result = await pi.exec(fallbackExecutable, ["update", "--extensions"], options);
      }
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
        const message = err instanceof Error ? err.message : String(err);
        ctx.ui.notify(`Extension auto-update failed: ${message}`, "error");
      }
    } catch {}
  } finally {
    try {
      if (readFileSync(LOCK_FILE, "utf8").trim() === String(process.pid)) {
        rmSync(LOCK_FILE, { force: true });
      }
    } catch {}
  }
}

export default function (pi: ExtensionAPI): void {
  pi.on("session_start", async (event, ctx) => {
    if (event?.reason !== "startup") {
      return;
    }
    if (isOffline()) {
      return;
    }
    if ((await lastRunDay()) === today()) {
      return;
    }
    void runPiUpdate(pi, ctx);
  });
}
