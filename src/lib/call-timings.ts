/**
 * THE CALLER'S SIDE OF A RING (Ahmad's order of 2026-12-16): what the person who rings sees under the name, and how long it rings. Pure: the facts in, the word out.
 *
 *   calling   «عم يتصل…»      the call went out; no device of the other person has said it is ringing yet
 *   ringing   «عم يرن…»       a device of theirs said it is ringing
 *   busy      «مشغول»        they are in another call, or they declined
 *   noAnswer  «ما رد»        it rang, nobody answered in time
 *   offline   «مش متصل هلق»  no device of theirs is on, or none said it rang within the reach time
 *   answered                  they answered: the timer starts
 *
 * The two times are the company's own numbers (`Organization.settings.calls`), never fixed in code: the defaults and the bounds below are only where they start.
 */
export const RING_STATES = ["calling", "ringing", "busy", "noAnswer", "offline", "answered"] as const;
export type RingState = (typeof RING_STATES)[number];

export interface CallTimings {
  /** how long a private call rings before it ends as «ما رد» */
  ringSeconds: number;
  /** how long a call may stay «عم يتصل…» (no device said it rings) before it reads «مش متصل هلق» */
  reachSeconds: number;
}

export const CALL_TIMINGS_DEFAULT: CallTimings = { ringSeconds: 30, reachSeconds: 8 };
export const CALL_TIMINGS_BOUNDS = { ringSeconds: { min: 15, max: 120 }, reachSeconds: { min: 3, max: 30 } } as const;
/** a few seconds past the ring: an answer that is on its way still counts */
export const NO_ANSWER_SLACK_MS = 5_000;

const clampInt = (v: unknown, min: number, max: number, fallback: number): number => {
  const n = typeof v === "number" && Number.isFinite(v) ? Math.round(v) : NaN;
  return Number.isNaN(n) ? fallback : Math.min(max, Math.max(min, n));
};

/** The company's timings from its settings (anything missing or out of bounds is the default or the nearest bound). */
export function timingsOf(settings: unknown): CallTimings {
  const calls = settings && typeof settings === "object" ? (settings as Record<string, unknown>)["calls"] : null;
  const c = calls && typeof calls === "object" ? (calls as Record<string, unknown>) : {};
  const b = CALL_TIMINGS_BOUNDS;
  return {
    ringSeconds: clampInt(c["ringSeconds"], b.ringSeconds.min, b.ringSeconds.max, CALL_TIMINGS_DEFAULT.ringSeconds),
    reachSeconds: clampInt(c["reachSeconds"], b.reachSeconds.min, b.reachSeconds.max, CALL_TIMINGS_DEFAULT.reachSeconds),
  };
}

/** The settings with these timings written in (everything else in them is kept). */
export function withTimings(settings: unknown, t: CallTimings): Record<string, unknown> {
  const base = settings && typeof settings === "object" && !Array.isArray(settings) ? { ...(settings as Record<string, unknown>) } : {};
  const calls = base["calls"] && typeof base["calls"] === "object" ? (base["calls"] as Record<string, unknown>) : {};
  return { ...base, calls: { ...calls, ringSeconds: t.ringSeconds, reachSeconds: t.reachSeconds } };
}

export interface RingFacts {
  /** the other person answered (their seat is joined) */
  answered: boolean;
  /** the call is over, and how: null while it goes on */
  endedHow: "declined" | "missed" | "answered" | null;
  ended: boolean;
  /** milliseconds since the call started */
  ageMs: number;
  /** a device of theirs said it is ringing */
  ringing: boolean;
  /** they are in another call right now */
  busyElsewhere: boolean;
  /** some device of theirs could hear a ring: a phone on the line or with a push address, a browser that agreed to be rung, or a screen open now */
  reachable: boolean;
  timings: CallTimings;
}

export function ringStateOf(f: RingFacts): RingState {
  if (f.answered || f.endedHow === "answered") return "answered";
  if (f.endedHow === "declined") return "busy";
  if (f.ended) {
    // it rang out: «ما رد» if a device said it rang, else the ring never reached anybody
    return f.ringing ? "noAnswer" : "offline";
  }
  if (f.busyElsewhere) return "busy";
  if (f.ringing) return "ringing";
  if (!f.reachable) return "offline";
  return f.ageMs < f.timings.reachSeconds * 1000 ? "calling" : "offline";
}
