import { createRequire } from "node:module";
import { join } from "node:path";

import { DefaultPackageManager, getAgentDir, SettingsManager, type ExtensionAPI } from "@earendil-works/pi-coding-agent";

const PACKAGE_NAME = "pi-codex-compaction";
const DEFAULT_THRESHOLD = "400000";

export default async function (pi: ExtensionAPI): Promise<void> {
  const cwd = process.cwd();
  const agentDir = getAgentDir();
  const packages = new DefaultPackageManager({
    cwd,
    agentDir,
    settingsManager: SettingsManager.create(cwd, agentDir, { projectTrusted: false }),
  });
  const packageDir = packages.getInstalledPath(`npm:${PACKAGE_NAME}`, "user");
  if (!packageDir) throw new Error(`${PACKAGE_NAME} is not installed`);

  const require = createRequire(join(packageDir, "package.json"));
  const { registerAutomaticCompaction } = await import(require.resolve(PACKAGE_NAME));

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
