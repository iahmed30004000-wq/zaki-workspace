#!/usr/bin/env node
// The «what is the newest version» file of the Flutter apps (`latest.json`), written by the release workflow and read by the apps' own updater.
//
// It names, for each app flavour and for Windows, the file to download, its SHA-256 and its size, and the build number (the Android versionCode — the apps
// compare it with their own). It holds no secret and no customer data. The apps check the SHA-256 and the size before they install anything.
//
//   node scripts/make-update-manifest.mjs --build 123 --name 5.0.0 --tag flutter-latest --android prod=a.apk --android next=b.apk [--windows installer.exe] > latest.json
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { basename } from "node:path";
import { pathToFileURL } from "node:url";

/** @param {string} path */
export function describeFile(path) {
  const bytes = readFileSync(path);
  return { file: basename(path), sha256: createHash("sha256").update(bytes).digest("hex"), size: bytes.length };
}

/**
 * @param {{ build: number, name: string, tag: string, publishedAt?: string, android?: Record<string, string>, windows?: string }} input
 */
export function buildManifest(input) {
  if (!Number.isInteger(input.build) || input.build < 1) throw new Error("the build number must be a whole number of 1 or more");
  if (!/^\d+\.\d+\.\d+$/.test(input.name)) throw new Error("the version name must look like 5.0.0");
  if (!/^[A-Za-z0-9._-]+$/.test(input.tag)) throw new Error("the tag may hold letters, digits, dot, dash and underscore only");
  const android = Object.fromEntries(Object.entries(input.android ?? {}).map(([flavour, path]) => [flavour, describeFile(path)]));
  const out = { schema: 1, build: input.build, name: input.name, tag: input.tag, publishedAt: input.publishedAt ?? new Date().toISOString(), android };
  if (input.windows) out.windows = describeFile(input.windows);
  if (Object.keys(android).length === 0 && !out.windows) throw new Error("a manifest with no file in it is no manifest");
  return out;
}

function parseArgs(argv) {
  const a = { android: {} };
  for (let i = 0; i < argv.length; i += 2) {
    const k = argv[i];
    const v = argv[i + 1];
    if (v === undefined) throw new Error(`${k} needs a value`);
    if (k === "--build") a.build = Number(v);
    else if (k === "--name") a.name = v;
    else if (k === "--tag") a.tag = v;
    else if (k === "--windows") a.windows = v;
    else if (k === "--android") {
      const at = v.indexOf("=");
      const flavour = v.slice(0, at);
      const path = v.slice(at + 1);
      if (at < 1 || !path) throw new Error("--android takes flavour=path");
      a.android[flavour] = path;
    } else throw new Error(`unknown option ${k}`);
  }
  return a;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) {
  try {
    process.stdout.write(`${JSON.stringify(buildManifest(parseArgs(process.argv.slice(2))), null, 2)}\n`);
  } catch (e) {
    console.error(String(e instanceof Error ? e.message : e));
    process.exit(1);
  }
}
