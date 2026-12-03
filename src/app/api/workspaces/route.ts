import { NextResponse } from "next/server";
import { z } from "zod";
import { audit, ForbiddenError, requireUser } from "@/server/auth";
import { withApi } from "@/server/api";
import { db } from "@/server/db";
import { notifyMembership } from "@/server/notify";
import { goHref } from "@/lib/space-link";
import { assertCan, requireActor } from "@/server/policy/actor";
import { can, effectiveCapabilities } from "@/server/policy/capabilities";
import { parseJson } from "@/server/validation";
import { createWorkspace } from "@/server/services/workspaces";
import { assertFeatureOn } from "@/server/services/features";
import { SPACE_TEMPLATE_KEYS } from "@/lib/spaces/templates";
import { accessibleWorkspaceIds } from "@/server/services/access";
import { openInSpaceWhere } from "@/server/policy/private-space";
import { unreadBySpace } from "@/server/chat/unread";
import { currentSpace } from "@/server/services/current-space";
import { foreignSpaceOf, overdueBySpace } from "@/server/services/nav-order";
import { orgSummaryOf } from "@/server/services/features";
import { requestsScopeHere, waitingBySpace, waitingRequestCount } from "@/server/services/work-requests";
import { log } from "@/server/log";
import { featureOn } from "@/lib/features";
import { SPACE_LAYOUTS, layoutOf, opensOnCards } from "@/lib/cards/shared";

/**
 * Workspace switcher — only the spaces the caller may open: the OWNER sees every space of the
 * company, everybody else (an ADMIN included) only the spaces they are in, and only while their
 * membership is ACTIVE. `canCreateSpaces` says whether they may open a new one in that organization.
 * Each space carries its emoji and `unread`: the messages and the notifications waiting for the person there (the number
 * beside it on the space switcher, like the accounts of a messaging app). «الشركة» comes first, then by name;
 * `currentSpaceId` is the space the person is in (the shell follows it after every navigation).
 *
 * N1.3 — the same ONE answer also carries `overdue` per space (the tasks assigned to the person that are late there) and, while the company's switch
 * `navV2` is on and `?path=` names ONE thing (a task, a project, …) of another space of the person's, `foreign`: the banner's line
 * («هاد من مساحة «X» [انتقل لها]»). The shell asks once per page (F1), so the spaces, the counts and the banner never cost a second request.
 *
 * W1.4 — and `waiting`: how many things wait for THIS person in «الطلبات» (the length of its «بانتظاري» tab: approvals, assignment requests,
 * tickets of their departments, cards and sheets they decide), the number on «الشغل». It is the caller's own count, only while the company's
 * switch `workRequests` is on (else 0), and 0 for an external partner. It is counted with the rows' own filters, so it never includes
 * what the person may not open.
 *
 * S5.8 — and, while the company's switches `spaceBadges` and `workRequests` are on, `waiting` on each space of the company they work in: what waits for THEM there (the
 * number beside the other spaces on the phone's drawer). It is `waitingBySpace`, the inbox's own count in one grouped read for every space: only for spaces the person
 * works in (the list above), nothing for a guest or an external partner, 0 where nothing waits. Left out (no key) while the switches are off or when the count fails.
 */
export async function GET(req: Request) {
  return withApi(async () => {
    const user = await requireUser();
    const orgs = await db.organizationMember.findMany({
      where: { userId: user.id, status: "ACTIVE" },
      orderBy: { createdAt: "asc" },
      select: {
        role: true,
        capabilities: true,
        revokedCapabilities: true,
        // a partner (an OWNER who is not the primary owner) loses `spaces.create` only when this is read: `can` needs it
        primaryOwner: true,
        spaceOnly: true,
        organization: {
          select: {
            id: true,
            name: true,
            keyPrefix: true,
          },
        },
      },
    });
    const wsIds = await accessibleWorkspaceIds(user.id);
    const workspaces = wsIds.length
      // private-space: only the ids `accessibleWorkspaceIds` answered
      ? await db.workspace.findMany({
          // archived spaces are off the switcher; the order is the one set on «كل المساحات»
          where: { id: { in: wsIds }, archivedAt: null },
          select: { id: true, name: true, slug: true, organizationId: true, kind: true, emoji: true, layout: true, isPrivate: true },
          orderBy: [{ position: "asc" }, { name: "asc" }],
        })
      : [];
    // what waits in each space, per organization (one query each)
    const unread: Record<string, number> = {};
    for (const m of orgs) Object.assign(unread, await unreadBySpace({ userId: user.id, orgId: m.organization.id, orgRole: m.role }));
    // …and the notifications of each space that are not read yet
    const bells = await db.notification.groupBy({
      by: ["workspaceId"],
      where: { userId: user.id, readAt: null, workspaceId: { not: null }, AND: [openInSpaceWhere(user.id)] },
      _count: { _all: true },
    });
    for (const b of bells) if (b.workspaceId) unread[b.workspaceId] = (unread[b.workspaceId] ?? 0) + b._count._all;
    // …and the overdue tasks of the person in each space (the number beside the unread one)
    // (only for the companies whose switch `navV2` is on: the old shell never draws it, so it costs the old shell nothing)
    const newShell = await Promise.all(orgs.map(async (m) => (featureOn((await orgSummaryOf(m.organization.id))?.settings, "navV2") ? m.organization.id : null)));
    const overdue = await overdueBySpace(user.id, newShell.filter((id): id is string => id !== null));
    // the company they work in is the oldest ACTIVE membership (`requireActor`)
    const first = orgs[0];
    // S5.8: what waits for the person in each space (null: the numbers are not sent)
    const badges = first
      ? await (async () => {
          const actor = await requireActor();
          if (actor.isExternal || actor.role === "GUEST") return null;
          const settings = (await orgSummaryOf(actor.orgId))?.settings;
          if (!featureOn(settings, "spaceBadges") || !featureOn(settings, "workRequests")) return null;
          return waitingBySpace(actor, workspaces.filter((w) => w.organizationId === actor.orgId).map((w) => w.id));
        })().catch((err: unknown) => {
          // a number that cannot be counted is no number: it never takes the spaces, the unread counts and the banner down with it
          log.warn("space_badges.count_failed", { message: err instanceof Error ? err.message : String(err) });
          return null;
        })
      : null;
    type Entry = { id: string; name: string; slug: string; emoji: string | null; holdsProjects: boolean; unread: number; overdue: number; waiting?: number; cards?: true; mfg?: true; private?: true };
    const byOrg = new Map<string, Entry[]>();
    const hqFirst = [...workspaces.filter((w) => w.kind === "HQ"), ...workspaces.filter((w) => w.kind !== "HQ")];
    for (const w of hqFirst) {
      const list = byOrg.get(w.organizationId) ?? [];
      // «الشركة» (HQ) is for announcements and the company's talk: no project is opened there
      list.push({
        id: w.id,
        name: w.name,
        slug: w.slug,
        emoji: w.emoji,
        holdsProjects: w.kind !== "HQ",
        unread: unread[w.id] ?? 0,
        overdue: overdue[w.id] ?? 0,
        ...(badges && first && w.organizationId === first.organization.id ? { waiting: badges.get(w.id) ?? 0 } : {}),
        // a space that opens on its cards («لوحات», «تصنيع»): the phone puts «اللوحات» first there, as the site's menu does.
        // Only on such a space (no key elsewhere), so the shape every other space has stays exactly as it was.
        ...(opensOnCards(layoutOf(w.layout)) ? { cards: true as const } : {}),
        // a space of «تصنيع»: the phone offers «مخزون التصنيع» there (the ledger decides again who may open it)
        ...(layoutOf(w.layout) === "MANUFACTURING" ? { mfg: true as const } : {}),
        // «مساحة خاصة» (the key only on such a space; the list holds it only for somebody it is open to)
        ...(w.isPrivate ? { private: true as const } : {}),
      });
      byOrg.set(w.organizationId, list);
    }
    // the space they are in now, in the company they work in
    const here = first ? await currentSpace({ userId: user.id, orgId: first.organization.id, role: first.role }) : null;
    // the banner: only for a page that is ONE thing of another space (`?path=`), and only while `navV2` is on
    const asked = new URL(req.url).searchParams.get("path");
    const foreign = asked ? await (async () => foreignSpaceOf(await requireActor(), asked))().catch(() => null) : null;
    // the number on «الشغل» (W1.4): the caller's own, the company they work in (the first membership, as `requireActor` picks it)
    const waiting = first
      ? await (async () => {
          const actor = await requireActor();
          if (actor.isExternal || !featureOn((await orgSummaryOf(actor.orgId))?.settings, "workRequests")) return 0;
          // B4: the space the person is in (inside «الشركة» or with none: all of them), the same number the page's «بانتظاري» heads
          return waitingRequestCount(actor, await requestsScopeHere(actor));
        })().catch((err: unknown) => {
          // a number that cannot be counted is no number: it never takes the spaces, the unread counts and the banner down with it
          log.warn("work_requests.count_failed", { message: err instanceof Error ? err.message : String(err) });
          return 0;
        })
      : 0;
    return NextResponse.json({
      currentSpaceId: here?.id ?? null,
      waiting,
      foreign,
      organizations: orgs.map((m) => ({
        id: m.organization.id,
        name: m.organization.name,
        keyPrefix: m.organization.keyPrefix,
        role: m.role,
        canCreateSpaces: can(m, "spaces.create"),
        workspaces: byOrg.get(m.organization.id) ?? [],
      })),
    });
  });
}

const createSchema = z.object({
  /** Optional: the organization the caller works in unless they name another one of theirs. */
  organizationId: z.string().min(1).optional(),
  name: z.string().trim().min(1).max(120),
  description: z.string().max(2000).optional(),
  /** People to put in the new space from the start (ACTIVE members of the same organization). */
  memberIds: z.array(z.string().min(1)).max(200).optional(),
  /** «نوع المساحة»: a general space (default) or a space of «لوحات» only. */
  layout: z.enum(SPACE_LAYOUTS).optional(),
  /** I1.2 «قالب»: one of the five templates (`src/lib/spaces/templates.ts`), behind the switch `spaceTemplates`. Nobody is added by it. */
  template: z.enum(SPACE_TEMPLATE_KEYS).optional(),
}).refine((v) => !v.template || !v.layout || v.layout === "STANDARD", { message: "spaces.template_layout", path: ["template"] });

/**
 * Opens a space. It needs the capability `spaces.create` (the owner and the admins by default; the owner
 * switches it on for a lead or a member by name, or off for an admin); the creator becomes the space ADMIN.
 */
export async function POST(req: Request) {
  return withApi(async () => {
    const actor = await requireActor();
    const input = await parseJson(createSchema, req);

    // the organization they work in, or another one of theirs when they name it: their rights THERE count
    let orgId = actor.orgId;
    let caps = actor.caps;
    if (input.organizationId && input.organizationId !== actor.orgId) {
      const member = await db.organizationMember.findUnique({
        where: { organizationId_userId: { organizationId: input.organizationId, userId: actor.userId } },
        select: { role: true, status: true, capabilities: true, revokedCapabilities: true, primaryOwner: true, spaceOnly: true },
      });
      if (!member || member.status !== "ACTIVE") throw new ForbiddenError("spaces.wrong_org");
      orgId = input.organizationId;
      caps = effectiveCapabilities(member);
    }
    assertCan({ caps }, "spaces.create");
    // a template is behind its switch, in THIS company (the one the space is made in); a request with none never reads the settings
    if (input.template) await assertFeatureOn(orgId, "spaceTemplates");

    const { workspace, added } = await createWorkspace(actor.userId, {
      organizationId: orgId,
      name: input.name,
      description: input.description ?? null,
      memberIds: input.memberIds,
      layout: input.layout,
      template: input.template,
    });
    if (added.length) {
      await notifyMembership({
        userIds: added,
        kind: "workspace",
        title: workspace.name,
        linkUrl: goHref(workspace.id),
        actorId: actor.userId,
        workspaceId: workspace.id,
      });
    }
    await audit("workspace.created", {
      actorId: actor.userId,
      orgId,
      target: workspace.id,
      meta: { name: workspace.name, ...(input.template ? { template: input.template } : {}) },
    });
    return NextResponse.json({ workspace }, { status: 201 });
  });
}
