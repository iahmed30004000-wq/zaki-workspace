import { describe, expect, it } from "vitest";
import { ALL_DOOR_PERMISSIONS, DOOR_WORK_PERMISSIONS, isSystemOnlyPermission } from "../src/server/door/tokens";
import { DEFAULT_SYSTEM_EXPIRY_DAYS, DOOR_SYSTEMS, doorSystem } from "../src/lib/door/systems";
import { AR } from "../src/lib/i18n/dict";

/** W1: the systems that may hold a door token — fixed names, fixed scopes. */
describe("the systems of «توكنات الأنظمة»", () => {
  it("«الميديا باير» holds its two v1 scopes plus the four of section 12 (the owner's requests of 2026-11-30), and nothing else", () => {
    const mb = doorSystem("mediabuyer");
    expect(mb?.name).toBe("الميديا باير");
    expect([...(mb?.permissions ?? [])].sort()).toEqual(["people.stats.read", "tasks.comment", "tasks.move", "tasks.read", "tasks.read.all", "tasks.write"]);
  });
  it("the scopes of section 12 are held by «الميديا باير» alone, are system-only, and have their words on both screens", () => {
    for (const p of DOOR_WORK_PERMISSIONS) {
      expect(isSystemOnlyPermission(p), p).toBe(true);
      expect(DOOR_SYSTEMS.filter((s) => (s.permissions as readonly string[]).includes(p)).map((s) => s.key), p).toEqual(["mediabuyer"]);
      expect(AR[`systok.perm.${p}`], p).toBeTruthy();
      expect(AR[`door.perm.${p}`], p).toBeTruthy();
    }
    for (const p of ["tasks.read", "tasks.write", "ideas.read", "mcp.tasks", "chat.structure", "messages.write"]) expect(isSystemOnlyPermission(p), p).toBe(false);
    // the page warns about moving in a person's name, with the fix beside it
    expect(AR["systok.move_warn"]).toMatch(/⚠️[\s\S]*🔧/u);
    expect(AR["door.err.system_only"]).toBeTruthy();
  });
  it("every scope is one the door knows, and a name of the language itself is no system", () => {
    for (const s of DOOR_SYSTEMS) for (const p of s.permissions) expect((ALL_DOOR_PERMISSIONS as readonly string[]).includes(p), p).toBe(true);
    for (const bad of ["constructor", "__proto__", "toString", "", null, undefined, 5, "MEDIABUYER"]) expect(doorSystem(bad), String(bad)).toBeNull();
  });
  it("the default expiry is 90 days, the system has its word on the page", () => {
    expect(DEFAULT_SYSTEM_EXPIRY_DAYS).toBe(90);
    for (const s of DOOR_SYSTEMS) expect(AR[`systok.system.${s.key}`]).toBe(s.name);
    for (const s of DOOR_SYSTEMS) for (const p of s.permissions) expect(AR[`systok.perm.${p}`], p).toBeTruthy();
  });
  it("«الإدارة العامة» (the ERP) holds exactly what its pusher uses — tasks, the boards read, cards — acts only as its own 🤖 account, and has its words on the page", () => {
    const erp = doorSystem("erp");
    expect(erp?.name).toBe("الإدارة العامة");
    expect([...(erp?.permissions ?? [])].sort()).toEqual(["messages.write", "tasks.read", "tasks.write"]);
    // nothing wider: no move, no comment, no read of the space's cards, no people numbers, no command, no MCP
    for (const wide of ["tasks.move", "tasks.comment", "tasks.read.all", "people.stats.read", "command.write", "command.read", "mcp.tasks", "mcp.chat", "chat.structure", "ideas.write"]) expect(erp?.permissions as readonly string[], wide).not.toContain(wide);
    expect(erp?.requiresAgent).toBe(true);
    expect(AR["systok.system.erp"]).toBe("الإدارة العامة");
    for (const p of erp?.permissions ?? []) expect(AR[`systok.perm.${p}`], p).toBeTruthy();
  });
});
