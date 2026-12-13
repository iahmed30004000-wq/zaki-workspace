import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { MUTE_PRESETS } from "@/lib/chat/row-preview";

/** The phone app's mute choices (flutter_app/lib/src/chat/mute.dart) are the site's own, in the same order and for the same lengths of time. */
describe("the mute presets of the phone app", () => {
  it("are the site's, in the same order and lengths", () => {
    const dart = readFileSync("flutter_app/lib/src/chat/mute.dart", "utf8");
    const block = /mutePresets = <MutePreset>\[([\s\S]*?)\n\];/.exec(dart)?.[1] ?? "";
    const rows = [...block.matchAll(/MutePreset\('([a-z0-9]+)', '([a-z.0-9]+)', Duration\((hours|days): (\d+)\)\)/g)].map((m) => ({
      key: m[1],
      labelKey: m[2],
      ms: Number(m[4]) * (m[3] === "hours" ? 3_600_000 : 24 * 3_600_000),
    }));
    expect(rows).toEqual(MUTE_PRESETS.map((p) => ({ key: p.key, labelKey: p.labelKey, ms: p.ms })));
  });
});
