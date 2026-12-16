import { describe, expect, it } from "vitest";
import { CALL_TIMINGS_BOUNDS, CALL_TIMINGS_DEFAULT, ringStateOf, timingsOf, withTimings, type RingFacts } from "../src/lib/call-timings";

const base: RingFacts = { answered: false, endedHow: null, ended: false, ageMs: 1_000, ringing: false, busyElsewhere: false, reachable: true, timings: CALL_TIMINGS_DEFAULT };

describe("the caller's word for a private call", () => {
  it("«عم يتصل…» while nothing of theirs has said it rings, «عم يرن…» once a device has", () => {
    expect(ringStateOf(base)).toBe("calling");
    expect(ringStateOf({ ...base, ringing: true })).toBe("ringing");
  });

  it("«مش متصل هلق» when no device could hear it, or none said it rang within the reach time", () => {
    expect(ringStateOf({ ...base, reachable: false })).toBe("offline");
    expect(ringStateOf({ ...base, ageMs: CALL_TIMINGS_DEFAULT.reachSeconds * 1000 })).toBe("offline");
    expect(ringStateOf({ ...base, ageMs: CALL_TIMINGS_DEFAULT.reachSeconds * 1000 - 1 })).toBe("calling");
    // a device that said it rings is not offline, however old the call is
    expect(ringStateOf({ ...base, ageMs: 25_000, ringing: true })).toBe("ringing");
  });

  it("«مشغول» for a person in another call and for one who declined", () => {
    expect(ringStateOf({ ...base, busyElsewhere: true })).toBe("busy");
    expect(ringStateOf({ ...base, ended: true, endedHow: "declined", ringing: true })).toBe("busy");
  });

  it("«ما رد» when it rang out, «مش متصل» when it ended and nothing ever rang", () => {
    expect(ringStateOf({ ...base, ended: true, endedHow: "missed", ringing: true })).toBe("noAnswer");
    expect(ringStateOf({ ...base, ended: true, endedHow: "missed", ringing: false })).toBe("offline");
  });

  it("answered wins over everything", () => {
    expect(ringStateOf({ ...base, answered: true, busyElsewhere: true, reachable: false })).toBe("answered");
    expect(ringStateOf({ ...base, ended: true, endedHow: "answered" })).toBe("answered");
  });
});

describe("the company's timings", () => {
  it("start at the defaults, and anything missing, odd or out of bounds is the default or the nearest bound", () => {
    expect(timingsOf(null)).toEqual(CALL_TIMINGS_DEFAULT);
    expect(timingsOf({})).toEqual(CALL_TIMINGS_DEFAULT);
    expect(timingsOf({ calls: { ringSeconds: "x", reachSeconds: NaN } })).toEqual(CALL_TIMINGS_DEFAULT);
    expect(timingsOf({ calls: { ringSeconds: 1, reachSeconds: 999 } })).toEqual({ ringSeconds: CALL_TIMINGS_BOUNDS.ringSeconds.min, reachSeconds: CALL_TIMINGS_BOUNDS.reachSeconds.max });
    expect(timingsOf({ calls: { ringSeconds: 45, reachSeconds: 10 } })).toEqual({ ringSeconds: 45, reachSeconds: 10 });
  });

  it("writing them keeps every other setting, and reading them back gives the same", () => {
    const settings = { features: { calls: true }, calls: { somethingElse: 1 } };
    const next = withTimings(settings, { ringSeconds: 40, reachSeconds: 6 });
    expect(next["features"]).toEqual({ calls: true });
    expect((next["calls"] as Record<string, unknown>)["somethingElse"]).toBe(1);
    expect(timingsOf(next)).toEqual({ ringSeconds: 40, reachSeconds: 6 });
  });
});
