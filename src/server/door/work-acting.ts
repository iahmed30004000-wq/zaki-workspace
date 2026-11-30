import { runAsUser } from "@/server/acting-as";
import * as moveRoute from "@/app/api/tasks/[id]/move/route";
import * as commentsRoute from "@/app/api/tasks/[id]/comments/route";
import * as ownerBoardRoute from "@/app/api/owner-board/route";
import type { Overview } from "@/server/services/owner-board";

/**
 * «الباب»، section 12: the ONLY place /api/v1 borrows a person's identity (src/server/acting-as.ts), and only to hand a request to a
 * route of the app that already decides everything:
 *
 *   moveCardAs     `POST /api/tasks/:id/move` as the person who moved the card. The app's route is the judge: the space, the team,
 *                  «المعنيين بس», «يضيف ويعدّل», the column of the board, the required fields of a finished task. It writes the
 *                  `task.moved` line of «سجل النشاط» under that person and sets or clears `completedAt` exactly as a drag in the app.
 *   commentCardAs  `POST /api/tasks/:id/comments` as the person who wrote the comment: the same judge, the same `task.commented` line of
 *                  «سجل النشاط», the same notice to the card's people.
 *   ownerBoardAs   `GET /api/owner-board` as the person who MADE the token: the numbers of «لوحة المالك» are computed by the board's
 *                  own code, for exactly the people that person may read, or not at all (404).
 *
 * Nothing here checks a token: the callers (src/server/services/api-door-work.ts) come after `authenticateDoor` and after
 * `resolveMover`, which decides WHO a token may name. Nothing here widens a right; it lets the existing checks see who is asking.
 * ⚠️ This file is on the short list of tests/mcp-acting-as.test.ts. A new use of `runAsUser` belongs in that test first.
 */
type Handler = (req: Request, ctx: { params: { id: string } }) => Promise<Response>;

export interface AppAnswer<T> {
  ok: boolean;
  status: number;
  /** The app's reason key (`section.edit_denied`, `task.not_found`, `fields.required` ...): a key, never free text. */
  reason: string | null;
  /** `fields.required` only: the project's required fields that are still empty (their labels, as the app's own screen names them). */
  missing: string[] | null;
  json: T | null;
}

async function answerOf<T>(res: Response): Promise<AppAnswer<T>> {
  const json = (await res.json().catch(() => null)) as (T & { error?: unknown; message?: unknown; details?: unknown }) | null;
  const key = (v: unknown) => (typeof v === "string" && /^[A-Za-z0-9_.-]{1,80}$/.test(v) ? v : null);
  const reason = res.ok ? null : (key(json?.message) ?? key(json?.error));
  const listed = reason === "fields.required" ? (json?.details as { missing?: unknown } | null | undefined)?.missing : null;
  // the app names each field as { id, label }: the label is what the person reads on the card
  const missing = Array.isArray(listed)
    ? listed.flatMap((m) => (m !== null && typeof m === "object" && typeof (m as { label?: unknown }).label === "string" ? [(m as { label: string }).label] : [])).slice(0, 50)
    : null;
  return { ok: res.ok, status: res.status, reason, missing, json: res.ok ? json : null };
}

export async function moveCardAs(personId: string, taskId: string, input: { columnId: string; index?: number }): Promise<AppAnswer<{ task: { id: string } }>> {
  const req = new Request(`http://door.internal/api/tasks/${encodeURIComponent(taskId)}/move`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ columnId: input.columnId, ...(input.index !== undefined ? { index: input.index } : {}) }),
  });
  return runAsUser(personId, async () => answerOf(await (moveRoute.POST as Handler)(req, { params: { id: taskId } })));
}

export async function commentCardAs(personId: string, taskId: string, text: string): Promise<AppAnswer<{ comment: { id: string; createdAt: string } }>> {
  const req = new Request(`http://door.internal/api/tasks/${encodeURIComponent(taskId)}/comments`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ body: text }),
  });
  return runAsUser(personId, async () => answerOf(await (commentsRoute.POST as Handler)(req, { params: { id: taskId } })));
}

export async function ownerBoardAs(makerId: string, window: { from?: string; to?: string }): Promise<AppAnswer<{ overview: Overview }>> {
  const url = new URL("http://door.internal/api/owner-board");
  if (window.from) url.searchParams.set("from", window.from);
  if (window.to) url.searchParams.set("to", window.to);
  return runAsUser(makerId, async () => answerOf(await (ownerBoardRoute.GET as unknown as (req: Request) => Promise<Response>)(new Request(url))));
}
