import { dayOfInstant, overdueDueFilter } from "@/lib/due-day";
import { zonedDayStart } from "@/lib/zoned-time";
import { db } from "@/server/db";
import { LOCAL_CONTEXT_LIMITS } from "@/server/ai/local-transport";
import { buildContext, redactTitle } from "@/server/ai/redact";
import type { RefTable } from "@/server/ai/redact";
import type { BoardAccess } from "@/server/policy/board";
import { isFeatureOn } from "@/server/services/features";
import { orgTimeZone } from "@/server/services/org-day";
import { loadScope } from "@/server/services/owner-assistant-data";
import { privateSpaceIds, sealedSpaceIds } from "@/server/policy/private-space";

/**
 * «المساعد» يعرف شغلك — the work picture the assistant contact gets with every question asked in a person's OWN conversation.
 *
 *   OWNER    the owner board's own numbers of the last 7 days (`loadScope` + `buildContext`: the SAME filter as «مساعد المالك», people
 *            as «موظف n», titles only when «allowTitles» is on) — only while «لوحة المالك» is on.
 *   OTHERS   only THEIR OWN open tasks (assigned to them or shared with them): a count, how many are late, how many they finished in
 *            the last 7 days, and at most 15 tasks (a title only with «allowTitles», after `redactTitle`). Never anybody else's.
 *   NEVER    a reward task, a message body, a file, a CRM row, a name when names are not allowed. Reading writes nothing.
 *
 * Its own switch («المساعد يعرف شغلك»): off, the contact answers from the conversation alone, as before.
 */

export const WORK_TASKS_MAX = 15;
/**
 * The owner's picture is cut to what a chat answer can carry: the board assistant allows 60 000 characters, but a gateway that routes a question
 * to whichever model is free may pick one with a short window, and a long request loses its FIRST part (this one) without a word.
 */
export const WORK_CONTEXT_LIMITS = { maxChars: 12_000, maxTasks: 25, maxTitles: 25 } as const;
const WEEK_MS = 7 * 86_400_000;

export interface AssistantWork {
  /** The JSON placed between <work>…</work>. */
  text: string;
  /** What the filter masked in the titles and names it carried. */
  masked: number;
  /** The references (U1, T5, S1, P2) of the text, to put real names back and to resolve a proposal. Empty for anybody but the owner. */
  refs: RefTable;
  /** The owner's own conversation: the assistant may propose actions (he approves each). */
  canPropose: boolean;
}

export async function loadAssistantWork(
  who: { orgId: string; userId: string; role: string },
  /** `readIn`: the space of the conversation the answer is written into (others may read it): no OTHER private space is in the picture */
  options: { allowNames: boolean; allowTitles: boolean; local: boolean; now?: Date; readIn?: string | null },
): Promise<AssistantWork | null> {
  if (!(await isFeatureOn(who.orgId, "assistantWorkData"))) return null;
  const now = options.now ?? new Date();
  const left = (await privateSpaceIds(who.orgId)).filter((id) => id !== options.readIn);
  if (who.role === "OWNER" && (await isFeatureOn(who.orgId, "ownerBoard"))) {
    const access: BoardAccess = {
      mode: "owner",
      orgId: who.orgId,
      viewerId: who.userId,
      reach: null,
      ownPage: true,
      companyWide: true,
      scope: { restricted: false, workspaceIds: [], teamIds: [], sealed: left },
    };
    const raw = await loadScope(access, { preset: "7" }, now);
    const limits = options.local ? LOCAL_CONTEXT_LIMITS : WORK_CONTEXT_LIMITS;
    const built = buildContext(raw, { allowNames: options.allowNames, allowTitles: options.allowTitles, ...limits });
    return { text: JSON.stringify({ scope: "company", ...built.context }), masked: built.masked, refs: built.refs, canPropose: true };
  }
  return ownWork(who, options, now, [...new Set([...left, ...(await sealedSpaceIds(who.userId, who.orgId))])]);
}

async function ownWork(
  who: { orgId: string; userId: string },
  options: { allowTitles: boolean; local: boolean },
  now: Date,
  left: readonly string[],
): Promise<AssistantWork> {
  const tz = await orgTimeZone(who.orgId);
  const today = dayOfInstant(now, tz);
  const todayStart = zonedDayStart(now, tz);
  const mine = { OR: [{ assigneeId: who.userId }, { coAssignees: { some: { userId: who.userId } } }] };
  // a reward task is the owner's alone: it is never counted or listed here
  const noReward = { OR: [{ rewardStatus: null }, { rewardStatus: { notIn: ["OPEN", "AWARDED"] } }] };
  // never a card of a private space that is closed to them, or of one the readers of the answer are not in
  const there = left.length ? { workspaceId: { notIn: [...left] } } : {};
  const open = { orgId: who.orgId, completedAt: null, archived: false, AND: [mine, noReward], ...there };
  const limit = options.local ? Math.min(WORK_TASKS_MAX, LOCAL_CONTEXT_LIMITS.maxTasks) : WORK_TASKS_MAX;
  const [rows, openTotal, overdue, finished] = await Promise.all([
    // task-visibility: the person's own tasks (assignee, co-assignee or creator) are theirs to see
    db.task.findMany({
      where: open,
      select: { title: true, priority: true, dueDate: true },
      orderBy: [{ dueDate: { sort: "asc", nulls: "last" } }, { createdAt: "asc" }],
      take: limit,
    }),
    // task-visibility: the person's own tasks (assignee, co-assignee or creator) are theirs to see
    db.task.count({ where: open }),
    // task-visibility: the person's own tasks (assignee, co-assignee or creator) are theirs to see
    db.task.count({ where: { ...open, dueDate: overdueDueFilter(now, tz) } }),
    // task-visibility: the person's own tasks (assignee, co-assignee or creator) are theirs to see
    db.task.count({ where: { orgId: who.orgId, completedAt: { gte: new Date(now.getTime() - WEEK_MS) }, AND: [mine, noReward], ...there } }),
  ]);
  let masked = 0;
  const tasks = rows.map((t, i) => {
    const due = t.dueDate ? dayOfInstant(t.dueDate, tz) : null;
    const base = { ref: `T${i + 1}`, priority: t.priority, due, late: due !== null && due < today };
    if (!options.allowTitles) return base;
    const title = redactTitle(t.title);
    masked += title.count;
    return { ...base, title: title.text };
  });
  const text = JSON.stringify({ scope: "mine", today, openTotal, overdue, finishedLast7Days: finished, tasksShown: tasks.length, tasks });
  return { text, masked, refs: {}, canPropose: false };
}
