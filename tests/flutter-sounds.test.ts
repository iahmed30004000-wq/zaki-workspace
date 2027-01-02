import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { CHAT_TONES } from "@/lib/chat/chime/tones";
import { RING_PATTERNS } from "@/lib/calls/tones";
import { RING_TONES } from "@/lib/calls/ring-prefs";
import { renderFlutterSounds } from "@/lib/sound-library/flutter";

/** The phone app draws the SAME tones as the site (flutter_app/lib/src/sounds): the generated list and the two pops are the site's, and the phone's behaviour is pinned to the site's rules. */
const dart = readFileSync("flutter_app/lib/src/sounds/sounds.g.dart", "utf8");

describe("the phone app's sounds are the site's", () => {
  it("carries every message tone, in the site's order, with every note and overtone", () => {
    const ids = [...dart.matchAll(/ChatTone\(id: '([^']+)'/g)].map((m) => m[1]);
    expect(ids).toEqual(CHAT_TONES.map((t) => t.id));
    const notes = [...dart.matchAll(/ToneNote\(hz:/g)].length;
    expect(notes).toBe(CHAT_TONES.reduce((n, t) => n + t.notes.length, 0));
    const overtones = [...dart.matchAll(/ToneOvertone\(\d/g)].length;
    expect(overtones).toBe(CHAT_TONES.reduce((n, t) => n + t.notes.reduce((m, note) => m + (note.overtones?.length ?? 0), 0), 0));
  });

  it("carries every drawn ringtone and the site's choices for the ring", () => {
    for (const id of Object.keys(RING_PATTERNS)) expect(dart).toContain(`'${id}': <RingNote>[`);
    expect(dart).toContain(`const List<String> ringTones = <String>[${RING_TONES.map((t) => `'${t}'`).join(", ")}];`);
  });

  it("is what the generator writes (a tone changed on the site is a tone changed on the phone)", () => {
    expect(dart.replace(/\r\n/g, "\n")).toBe(renderFlutterSounds());
  });

  it("plays the site's two pops: the same files, listed as assets of the app", () => {
    for (const name of ["sent.mp3", "received.mp3"]) {
      expect(readFileSync(`flutter_app/assets/sounds/${name}`).equals(readFileSync(`public/sounds/${name}`))).toBe(true);
      expect(readFileSync("flutter_app/pubspec.yaml", "utf8")).toContain(`- assets/sounds/${name}`);
    }
  });

  it("keeps the site's rules: the gap of a sent pop, the gap of a mention, a tone's freshness and spacing", () => {
    const sounds = readFileSync("src/lib/chat/sounds.ts", "utf8");
    expect(sounds).toContain("SOUND_GAP_MS = 100");
    expect(sounds).toContain("MENTION_REPEAT_GAP_MS = 180");
    expect(sounds).toContain("volume = 0.6");
    const app = readFileSync("flutter_app/lib/src/sounds/chat_sounds.dart", "utf8");
    expect(app).toContain("Duration(milliseconds: 100)");
    expect(app).toContain("Duration(milliseconds: 180)");
    expect(app).toContain("popVolume = 0.6");
    const decide = readFileSync("src/lib/chat/chime/decide.ts", "utf8");
    expect(decide).toContain("CHIME_FRESH_MS = 30_000");
    expect(decide).toContain("CHIME_GAP_MS = 1000");
    const rules = readFileSync("flutter_app/lib/src/sounds/chime_rules.dart", "utf8");
    expect(rules).toContain("Duration(seconds: 30)");
    expect(rules).toContain("Duration(seconds: 1)");
  });

  it("asks the site's company switch through GET /api/me (`chatSounds`)", () => {
    expect(readFileSync("src/app/api/me/route.ts", "utf8")).toContain('"chatSounds"');
    expect(readFileSync("flutter_app/lib/src/net/models.dart", "utf8")).toContain("json['chatSounds'] == true");
  });
});
