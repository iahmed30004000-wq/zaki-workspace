import { describe, expect, it } from "vitest";
import { COMMAND_ORDER_TYPES, parseCommandOrder } from "../src/server/door/command-payload";
import { ALL_DOOR_PERMISSIONS, DOOR_COMMAND_PERMISSIONS, DOOR_PERMISSIONS, isSystemOnlyPermission, permits } from "../src/server/door/tokens";
import { doorSystem } from "../src/lib/door/systems";
import { AR } from "../src/lib/i18n/dict";

/** «مركز القيادة»: the contract of the write door's body, and the scopes of its system. Pure, no database: tests/db/command-door.test.ts has the doors. */
const good = { type: "workspace.create_task", idempotency_key: "cmd-2026-12-04-0001", role: "الميديا باير", title_ar: "مهمة", details_ar: "تفاصيل", due_at: "2026-12-20" };

describe("the order body", () => {
  it("accepts the one type with exactly the contract's fields", () => {
    expect(COMMAND_ORDER_TYPES).toEqual(["workspace.create_task"]);
    const r = parseCommandOrder(good);
    expect(r.ok).toBe(true);
    if (r.ok) expect(r.data).toEqual(good);
  });
  it("takes details_ar and due_at as optional, and due_at as an ISO instant, a day or null", () => {
    const { details_ar: _d, due_at: _u, ...bare } = good;
    expect(parseCommandOrder(bare).ok).toBe(true);
    expect(parseCommandOrder({ ...good, due_at: "2026-12-20T10:00:00+02:00" }).ok).toBe(true);
    expect(parseCommandOrder({ ...good, due_at: null, details_ar: null }).ok).toBe(true);
  });
  it("answers any other type with the typed error, before looking at the other fields", () => {
    for (const type of ["workspace.delete_task", "x", "", 1, null]) {
      const r = parseCommandOrder({ type, anything: 1 });
      expect(r).toEqual({ ok: false, code: "door.command.unsupported_type", supported: ["workspace.create_task"] });
    }
    expect(parseCommandOrder({ ...good, type: undefined }).ok).toBe(false);
    expect(parseCommandOrder({}).ok).toBe(false);
  });
  it("is strict: an undeclared field is refused, never ignored", () => {
    const r = parseCommandOrder({ ...good, priority: "HIGH" });
    expect(r.ok).toBe(false);
    if (!r.ok && r.code === "door.validation_failed") expect(r.issues[0]?.message).toContain("priority");
  });
  it("refuses a body that is not an object, a bad key, a bad date and a NUL", () => {
    for (const body of [null, [], "x", 5]) expect(parseCommandOrder(body).ok, JSON.stringify(body)).toBe(false);
    for (const idempotency_key of ["short", "has space here", "é".repeat(10), "a".repeat(129)]) expect(parseCommandOrder({ ...good, idempotency_key }).ok, idempotency_key).toBe(false);
    for (const due_at of ["20/12/2026", "1999-12-31", "2101-01-01", "2026-13-40"]) expect(parseCommandOrder({ ...good, due_at }).ok, due_at).toBe(false);
    expect(parseCommandOrder({ ...good, title_ar: "a\u0000b" }).ok).toBe(false);
    expect(parseCommandOrder({ ...good, title_ar: "   " }).ok).toBe(false);
  });
  it("refuses customer data by the name of a field and by a phone number in a text, never echoing the value", () => {
    expect(parseCommandOrder({ ...good, customer_name: "x" })).toEqual({ ok: false, code: "door.customer_data_rejected", keys: ["customer_name"] });
    const phone = parseCommandOrder({ ...good, title_ar: "اتصل 0791234567" });
    expect(phone).toEqual({ ok: false, code: "door.customer_data_rejected", keys: ["title_ar"] });
    expect(JSON.stringify(phone)).not.toContain("0791234567");
    // a date is not a phone number
    expect(parseCommandOrder({ ...good, details_ar: "قبل 2026-12-20 بالتأكيد" }).ok).toBe(true);
  });
});

describe("the scopes of «مركز القيادة»", () => {
  it("are two, system-only, and never part of v1's own list", () => {
    expect([...DOOR_COMMAND_PERMISSIONS]).toEqual(["command.read", "command.write"]);
    for (const p of DOOR_COMMAND_PERMISSIONS) {
      expect(isSystemOnlyPermission(p), p).toBe(true);
      expect((ALL_DOOR_PERMISSIONS as readonly string[]).includes(p)).toBe(true);
      expect((DOOR_PERMISSIONS as readonly string[]).includes(p)).toBe(false);
      expect(AR[`systok.perm.${p}`], p).toBeTruthy();
      expect(AR[`door.perm.${p}`], p).toBeTruthy();
    }
  });
  it("do not imply each other or any v1 scope: writing is not reading, and neither is a task scope", () => {
    expect(permits(["command.write"], "command.read")).toBe(false);
    expect(permits(["command.read"], "command.write")).toBe(false);
    expect(permits(["command.read", "command.write"], "tasks.read")).toBe(false);
    expect(permits(["command.write"], "tasks.write")).toBe(false);
    expect(permits(["tasks.write", "tasks.read.all"], "command.read")).toBe(false);
  });
  it("belong to one system that must act as a 🤖 account, warned about with its fix", () => {
    const s = doorSystem("command");
    expect(s?.name).toBe("مركز القيادة");
    expect([...(s?.permissions ?? [])]).toEqual(["command.read", "command.write"]);
    expect(s?.requiresAgent).toBe(true);
    expect(doorSystem("mediabuyer")?.requiresAgent).toBeUndefined();
    expect(AR["systok.command_warn"]).toMatch(/⚠️[\s\S]*🔧/u);
    expect(AR["door.err.system_agent"]).toBeTruthy();
  });
});
