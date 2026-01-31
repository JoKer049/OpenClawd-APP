#!/usr/bin/env node
/**
 * One-off script: enable webhook and set hooks.token in moltbot config.
 * Usage: node scripts/enable-webhook.mjs [TOKEN]
 *   If TOKEN is omitted, a random token is generated.
 * Run from repo root so node_modules (json5) is available.
 */
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);

function resolveUserPath(input) {
  const trimmed = String(input).trim();
  if (!trimmed) return trimmed;
  if (trimmed.startsWith("~")) {
    return path.resolve(trimmed.replace(/^~(?=$|[\\/])/, os.homedir()));
  }
  return path.resolve(trimmed);
}

function resolveStateDir(env = process.env, homedir = () => os.homedir()) {
  const override = env.MOLTBOT_STATE_DIR?.trim() || env.CLAWDBOT_STATE_DIR?.trim();
  if (override) return resolveUserPath(override);
  const legacyDir = path.join(homedir(), ".clawdbot");
  const newDir = path.join(homedir(), ".moltbot");
  const hasLegacy = fs.existsSync(legacyDir);
  const hasNew = fs.existsSync(newDir);
  if (!hasLegacy && hasNew) return newDir;
  return legacyDir;
}

function resolveConfigPath(env = process.env) {
  const pathOverride = env.MOLTBOT_CONFIG_PATH?.trim() || env.CLAWDBOT_CONFIG_PATH?.trim();
  if (pathOverride) return resolveUserPath(pathOverride);
  const stateDir = resolveStateDir(env);
  const candidates = [
    path.join(stateDir, "moltbot.json"),
    path.join(stateDir, "clawdbot.json"),
  ];
  const existing = candidates.find((c) => {
    try {
      return fs.existsSync(c);
    } catch {
      return false;
    }
  });
  if (existing) return existing;
  return path.join(stateDir, "moltbot.json");
}

function generateToken() {
  try {
    const crypto = require("node:crypto");
    return crypto.randomBytes(32).toString("base64");
  } catch {
    return "change-me-to-a-long-random-string-" + Date.now();
  }
}

async function main() {
  const token = process.argv[2]?.trim() || generateToken();
  const configPath = resolveConfigPath();

  let config = {};
  if (fs.existsSync(configPath)) {
    const raw = fs.readFileSync(configPath, "utf-8");
    try {
      const JSON5 = (await import("json5")).default;
      config = JSON5.parse(raw);
    } catch (e) {
      try {
        config = JSON.parse(raw);
      } catch (e2) {
        console.error("Failed to parse config:", configPath, e2?.message || e?.message);
        process.exit(1);
      }
    }
  } else {
    const dir = path.dirname(configPath);
    if (!fs.existsSync(dir)) {
      fs.mkdirSync(dir, { recursive: true });
    }
  }

  config.hooks = { ...config.hooks, enabled: true, token };
  fs.writeFileSync(configPath, JSON.stringify(config, null, 2), "utf-8");

  console.log("Webhook enabled.");
  console.log("Config path:", configPath);
  console.log("hooks.enabled: true");
  console.log("hooks.token:  ", token);
  console.log("");
  console.log("Test with:");
  console.log(
    `  curl -X POST http://127.0.0.1:18789/hooks/wake \\\n    -H 'Authorization: Bearer ${token}' \\\n    -H 'Content-Type: application/json' \\\n    -d '{"text":"测试唤醒","mode":"now"}'`,
  );
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
