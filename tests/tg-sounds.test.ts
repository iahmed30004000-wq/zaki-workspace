import { readFileSync } from "node:fs";
import path from "node:path";
import { afterEach, describe, expect, it, vi } from "vitest";
import { arrivalSoundOf } from "@/lib/chat/v2/pane/arrival-sound";
import { playChatSound, resetSoundGap, SOUND_GAP_MS } from "@/lib/chat/sounds";
import { CHAT_TONES, DEFAULT_CHAT_TONE, toneLength } from "@/lib/chat/chime/tones";
import type { MessageDto } from "@/server/chat/dto";

const read = (p: string) => readFileSync(path.resolve(__dirname, "..", p), "utf8");

/** Telegram parity, PR 7 (docs/telegram-parity/gap: SO-03, SO-04, SO-05, SO-06). */
const msg = (id: string, over: Partial<MessageDto> = {}) => ({ id, mine: false, kind: "TEXT", body: "x", silent: false, mentions: [], mentionAll: false, ...over }) as unknown as MessageDto;
const arrival = { previousNewestId: "a", messages: [msg("a"), msg("b")], meId: "me" };

describe("the sound of a message arriving in the open chat", () => {
  it("is the tick when the chat is not muted, and nothing when it is (Android)", () => {
    expect(arrivalSoundOf({ ...arrival, muted: false })).toBe("received");
    expect(arrivalSoundOf({ ...arrival, muted: true })).toBeNull();
  });
});

describe("the tick of a sent message", () => {
  it("is not played for a message sent «بدون صوت», at all three places that send", () => {
    const src = read("src/lib/chat/v2/composer/use-composer.ts");
    expect((src.match(/silent !== true\) playChatSound\("sent"\)/g) ?? []).length).toBe(3);
    expect(src).not.toMatch(/\n\s+playChatSound\("sent"\);/);
  });

  describe("plays at most once in 100 ms", () => {
    afterEach(() => { vi.unstubAllGlobals(); resetSoundGap(); });
    it("two sends in a burst make one tick", () => {
      const made: string[] = [];
      vi.stubGlobal("Audio", class { volume = 1; constructor(url: string) { made.push(url); } play() { return Promise.resolve(); } });
      const storage = { getItem: () => null, setItem: () => undefined, removeItem: () => undefined };
      vi.useFakeTimers();
      vi.setSystemTime(10_000);
      playChatSound("sent", storage);
      playChatSound("sent", storage);
      vi.setSystemTime(10_000 + SOUND_GAP_MS + 1);
      playChatSound("sent", storage);
      vi.useRealTimers();
      expect(SOUND_GAP_MS).toBe(100);
      expect(made).toEqual(["/sounds/sent.mp3", "/sounds/sent.mp3"]);
    });
  });
});

describe("the chime for another chat", () => {
  it("is a two-note tone of about a second (Telegram's: 390 then 523 Hz, about 1.06 s) and the default", () => {
    const duo = CHAT_TONES.find((t) => t.id === "duo")!;
    expect(DEFAULT_CHAT_TONE).toBe("duo");
    expect(duo.notes.map((n) => n.hz)).toEqual([392, 523]);
    expect(toneLength(duo)).toBeGreaterThan(1.0);
    expect(toneLength(duo)).toBeLessThan(1.1);
  });
});
