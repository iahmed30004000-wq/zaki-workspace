#!/usr/bin/env node
// Writes the two tones the CALLER hears while a private call goes out: the ringback («عم يرن…») and the busy tone («مشغول»). Plain sine waves, made here, so no
// third-party sound is in them (nothing to credit): the ringback is two tones (440 + 480 Hz) for 1 s then 3 s of quiet; the busy tone is 480 + 620 Hz in half-second beats.
//
//   node scripts/make-call-tones.mjs flutter_app/assets/sounds
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const RATE = 8000;

/** @param {number[]} freqs @param {number} seconds @param {number} gain */
function tone(freqs, seconds, gain = 0.28) {
  const n = Math.round(seconds * RATE);
  const out = new Float32Array(n);
  const fade = Math.round(0.02 * RATE);
  for (let i = 0; i < n; i++) {
    let v = 0;
    for (const f of freqs) v += Math.sin((2 * Math.PI * f * i) / RATE);
    v = (v / freqs.length) * gain;
    // a short fade at both ends: no click
    const edge = Math.min(i, n - 1 - i);
    out[i] = edge < fade ? v * (edge / fade) : v;
  }
  return out;
}

const quiet = (seconds) => new Float32Array(Math.round(seconds * RATE));

/** @param {Float32Array[]} parts */
export function wav(parts) {
  const total = parts.reduce((a, p) => a + p.length, 0);
  const buf = Buffer.alloc(44 + total * 2);
  buf.write("RIFF", 0);
  buf.writeUInt32LE(36 + total * 2, 4);
  buf.write("WAVEfmt ", 8);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20); // PCM
  buf.writeUInt16LE(1, 22); // mono
  buf.writeUInt32LE(RATE, 24);
  buf.writeUInt32LE(RATE * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write("data", 36);
  buf.writeUInt32LE(total * 2, 40);
  let at = 44;
  for (const p of parts) for (const s of p) buf.writeInt16LE(Math.round(Math.max(-1, Math.min(1, s)) * 32767), (at += 2) - 2);
  return buf;
}

export const ringback = () => wav([tone([440, 480], 1), quiet(3)]);
export const busy = () => wav([tone([480, 620], 0.5), quiet(0.5), tone([480, 620], 0.5), quiet(0.5), tone([480, 620], 0.5), quiet(0.5), tone([480, 620], 0.5), quiet(0.5)]);

if (process.argv[1] && import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  const dir = process.argv[2];
  if (!dir) throw new Error("usage: make-call-tones.mjs <folder>");
  mkdirSync(dir, { recursive: true });
  writeFileSync(join(dir, "ringback.wav"), ringback());
  writeFileSync(join(dir, "busy.wav"), busy());
}
