import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { FLUTTER_KEYS } from "@/lib/i18n/flutter";

/** The phone app's «مهامي» tabs (flutter_app/lib/src/work/work_state.dart) are the site's own six, and every word the work screens use is a key of the generated file. */
describe("the work screens of the phone app", () => {
  it("show exactly the tabs of the site's «مهامي» (the same six names; the order is the phone's)", () => {
    const site = readFileSync("src/server/services/my-work.ts", "utf8");
    const siteTabs = [...(/MY_WORK_TABS = \[([^\]]*)\]/.exec(site)?.[1] ?? "").matchAll(/"([a-z]+)"/g)].map((m) => m[1]);
    const dart = readFileSync("flutter_app/lib/src/work/work_state.dart", "utf8");
    const phoneTabs = [...(/myWorkTabs = <String>\[([^\]]*)\]/.exec(dart)?.[1] ?? "").matchAll(/'([a-z]+)'/g)].map((m) => m[1]);
    expect(siteTabs).toHaveLength(6);
    expect([...phoneTabs].sort()).toEqual([...siteTabs].sort());
  });

  it("have a word for every tab and every priority they draw", () => {
    const keys = new Set(FLUTTER_KEYS);
    for (const tab of ["today", "overdue", "upcoming", "mine", "created", "completed"]) expect(keys.has(`mywork.tab.${tab}`)).toBe(true);
    for (const p of ["URGENT", "HIGH", "NORMAL", "LOW", "NONE"]) expect(keys.has(`priority.${p}`)).toBe(true);
  });

  it("read the quick moments of «ذكّرني» from the site's own words", () => {
    const keys = new Set(FLUTTER_KEYS);
    for (const k of ["reminder.snooze_hour", "reminder.snooze_tomorrow", "appshell.work.tonight"]) expect(keys.has(k)).toBe(true);
  });
});
