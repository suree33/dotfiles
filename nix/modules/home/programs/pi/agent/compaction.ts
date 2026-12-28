import { createRequire } from "node:module";
import { join } from "node:path";

import { getAgentDir, type ExtensionAPI } from "@earendil-works/pi-coding-agent";

const DEFAULT_THRESHOLD = "400000";

export default async function (pi: ExtensionAPI): Promise<void> {
  const require = createRequire(join(getAgentDir(), "npm", "package.json"));
  const { registerAutomaticCompaction } = await import(require.resolve("pi-codex-compaction"));

  registerAutomaticCompaction({
    ...pi,
    registerFlag(name, options) {
      if (name !== "server-compaction-threshold") {
        pi.registerFlag(name, options);
        return;
      }
      pi.registerFlag(name, {
        type: "string",
        default: DEFAULT_THRESHOLD,
        description: `Server compaction threshold in tokens (>=1000; default: ${DEFAULT_THRESHOLD})`,
      });
    },
  } satisfies ExtensionAPI);
}
