import { db } from "@/server/db";
import { ForbiddenError, NotFoundError, type OrgAccessContext } from "@/server/auth";
import { dropOutsidersFromLiveCalls } from "@/server/calls/calls";
import { forgetTypingFacts } from "@/server/chat/typing-gate";
import { log } from "@/server/log";
import { isPrimaryOwnerOf } from "@/server/policy/private-space";
import type { Prisma } from "@prisma/client";

/**
 * «مساحة خاصة» — THE SWITCH of one space (the owner's order of 2026-12-03). Any space has it, it is OFF for every space
 * until the company's PRIMARY owner turns it on, and only he turns it on or off: not a partner, not an ADMIN, not the
 * space's own admins or members (403 for somebody who may open the space; somebody who may not gets what the space's
 * door answers). What ON means is decided in src/server/policy/private-space.ts; OFF is an ordinary space again.
 *
 * Every change is one line of the activity log (who, which space, on or off), and the open screens of everybody in the
 * company are told at once, so nothing they may no longer see stays on them.
 */

export const PRIVACY_ACTION_ON = "workspace.private_on";
export const PRIVACY_ACTION_OFF = "workspace.private_off";

/** The caller has already passed the space's own door (`requireWorkspace`). Setting the value it already has changes nothing and logs nothing. */
export async function setSpacePrivacy(
  ctx: Pick<OrgAccessContext, "userId" | "orgId">,
  workspaceId: string,
  isPrivate: boolean,
): Promise<{ id: string; isPrivate: boolean; changed: boolean }> {
  if (!(await isPrimaryOwnerOf(ctx.userId, ctx.orgId))) throw new ForbiddenError("spaces.private_owner_only");
  const changed = await db.$transaction(async (tx) => {
    // private-space: the switch's own row lock, after the primary-owner check
    await tx.$queryRaw`SELECT "id" FROM "Workspace" WHERE "id" = ${workspaceId} FOR UPDATE`;
    const space = await tx.workspace.findFirst({
      // private-space: the primary owner's own door (checked above): the one space he is switching
      where: { id: workspaceId, organizationId: ctx.orgId },
      select: { isPrivate: true, name: true },
    });
    if (!space) throw new NotFoundError("workspace.not_found");
    if (space.isPrivate === isPrivate) return false;
    await tx.workspace.update({ where: { id: workspaceId }, data: { isPrivate } });
    await tx.auditLog.create({
      data: {
        action: isPrivate ? PRIVACY_ACTION_ON : PRIVACY_ACTION_OFF,
        actorId: ctx.userId,
        orgId: ctx.orgId,
        target: workspaceId,
        workspaceId,
        meta: { private: isPrivate, name: space.name },
      },
    });
    // «your access changed»: one event per person, for them alone (their client starts over, the live line forgets what they may read)
    const people = await tx.organizationMember.findMany({ where: { organizationId: ctx.orgId, status: "ACTIVE" }, select: { userId: true } });
    await tx.realtimeEvent.createMany({
      data: people.map((p) => ({ orgId: ctx.orgId, kind: "membership.changed", ids: { userId: p.userId, targetUserId: p.userId } as Prisma.InputJsonValue })),
    });
    return true;
  });
  if (changed) {
    const people = await db.organizationMember.findMany({ where: { organizationId: ctx.orgId, status: "ACTIVE" }, select: { userId: true } });
    for (const p of people) forgetTypingFacts(p.userId); // «يكتب الآن» forgets what it remembered
    // and whoever is not of it leaves the calls running in it (the switch is already saved: a failure here never undoes it)
    if (isPrivate) {
      await dropOutsidersFromLiveCalls(ctx.orgId, workspaceId, ctx.userId).catch((err: unknown) => log.error("privacy.calls_not_cleared", { workspaceId, message: err instanceof Error ? err.message : String(err) }));
    }
  }
  return { id: workspaceId, isPrivate, changed };
}
