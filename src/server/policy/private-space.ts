import { Prisma } from "@prisma/client";
import { db } from "@/server/db";

/**
 * A PRIVATE SPACE («مساحة خاصة», `Workspace.isPrivate`; the owner's order of 2026-12-03): it is seen and entered ONLY by its
 * members (a `WorkspaceMember` row) and by the company's PRIMARY owner (`OrganizationMember.primaryOwner`). Nothing else
 * reaches it: not the OWNER rank (a partner), not an ADMIN, not a space manager who is not in it, not a capability
 * (`tasks.see_all`, `projects.view`, silent oversight `archive.view`).
 *
 * THE ONE PLACE that decides it. Every path that finds a space, or anything inside one, for somebody who might be let in by
 * rank asks one of these:
 *  - `openSpaceWhere(userId)`        a Prisma filter on `Workspace` rows (AND it into the query);
 *  - `openInSpaceWhere(userId)`      the same for a row with a nullable `workspaceId` + `workspace` relation;
 *  - `openConversationWhere(userId)` the same for a `Conversation` (`spaceId` + `space`);
 *  - `openSpaceSql(userId, column)`  the same as a SQL fragment, for raw queries;
 *  - `sealedSpaceIds(userId, orgId)` the ids closed to this person, for a table that holds only the id;
 *  - `maySeeSpace(userId, spaceId)`  one space, one person;
 *  - `audienceOfSpace(spaceId, ids)` who among these people may hear about it (notifications, push, live events).
 *
 * A space that is not private is untouched by every one of them.
 */

/** The company's primary owner, ACTIVE: the one person a private space is open to without a row. */
export const PRIMARY_OWNER_ROW = { primaryOwner: true, role: "OWNER", status: "ACTIVE" } satisfies Prisma.OrganizationMemberWhereInput;

/** Is this membership row the primary owner's? (`status` left out: the caller has already judged it.) */
export function isPrimaryOwnerRow(row: { role: string; primaryOwner?: boolean | null; status?: string | null } | null | undefined): boolean {
  return !!row && row.role === "OWNER" && row.primaryOwner === true && (row.status === undefined || row.status === null || row.status === "ACTIVE");
}

/** The pure rule: may somebody with these two facts see a space that is (or is not) private? */
export function spaceOpenTo(space: { isPrivate?: boolean | null }, who: { isMember: boolean; primaryOwner: boolean }): boolean {
  return space.isPrivate !== true || who.isMember || who.primaryOwner;
}

/** The condition a `Workspace` row must meet to be shown to this person AT ALL (on top of whatever the caller already asks). */
export function openSpaceWhere(userId: string): Prisma.WorkspaceWhereInput {
  return {
    OR: [
      { isPrivate: false },
      { members: { some: { userId } } },
      { organization: { members: { some: { userId, ...PRIMARY_OWNER_ROW, status: "ACTIVE" } } } },
    ],
  };
}

/** The same for a row that belongs to a space or to none (`workspaceId` nullable, relation `workspace`). */
export function openInSpaceWhere(userId: string): { OR: [{ workspaceId: null }, { workspace: Prisma.WorkspaceWhereInput }] } {
  return { OR: [{ workspaceId: null }, { workspace: openSpaceWhere(userId) }] };
}

/** The same for a conversation: a topic, a DM or a group of a private space is that space's. */
export function openConversationWhere(userId: string): Prisma.ConversationWhereInput {
  return { OR: [{ spaceId: null }, { space: openSpaceWhere(userId) }] };
}

/**
 * The same as a SQL condition on a column that holds a space id (NULL passes). `column` is SQL written by the caller
 * (`Prisma.sql\`c."spaceId"\``), never text from a request.
 */
export function openSpaceSql(userId: string, column: Prisma.Sql): Prisma.Sql {
  return Prisma.sql`NOT EXISTS (
    SELECT 1 FROM "Workspace" zkp WHERE zkp."id" = ${column} AND zkp."isPrivate" = true
      AND NOT EXISTS (SELECT 1 FROM "WorkspaceMember" zkm WHERE zkm."workspaceId" = zkp."id" AND zkm."userId" = ${userId})
      AND NOT EXISTS (
        SELECT 1 FROM "OrganizationMember" zko WHERE zko."organizationId" = zkp."organizationId" AND zko."userId" = ${userId}
          AND zko."primaryOwner" = true AND zko."role" = 'OWNER' AND zko."status" = 'ACTIVE'
      )
  )`;
}

type Client = Pick<Prisma.TransactionClient, "workspace">;

/** The private spaces of this company that are CLOSED to this person (empty for the primary owner, and where nothing is private). */
export async function sealedSpaceIds(userId: string, orgId: string | readonly string[], client: Client = db): Promise<string[]> {
  const rows = await client.workspace.findMany({
    // private-space: this IS the helper: the private rows that fail `openSpaceWhere`
    where: { organizationId: typeof orgId === "string" ? orgId : { in: [...orgId] }, isPrivate: true, NOT: openSpaceWhere(userId) },
    select: { id: true },
  });
  return rows.map((r) => r.id);
}

/** Every private space of the company, whoever asks: for what leaves the app on the company's behalf and belongs to no person. */
export async function privateSpaceIds(orgId: string, client: Client = db): Promise<string[]> {
  const rows = await client.workspace.findMany({
    // private-space: this IS the helper: the list of the private rows themselves
    where: { organizationId: orgId, isPrivate: true },
    select: { id: true },
  });
  return rows.map((r) => r.id);
}

/** Is this person the ACTIVE primary owner of this company? */
export async function isPrimaryOwnerOf(userId: string, orgId: string, client: Pick<Prisma.TransactionClient, "organizationMember"> = db): Promise<boolean> {
  const n = await client.organizationMember.count({ where: { organizationId: orgId, userId, ...PRIMARY_OWNER_ROW, status: "ACTIVE" } });
  return n > 0;
}

/**
 * ADDING A PERSON to a private space is the primary owner's alone: of these spaces, the private ones this actor may not put
 * anybody into (empty for the primary owner, and for spaces that are not private). Not the space's own admins, not its
 * members, not a partner. The caller refuses the whole request when this is not empty.
 */
export async function privateSpacesNotTheirsToFill(
  actorId: string,
  spaceIds: readonly string[],
  client: Client = db,
): Promise<string[]> {
  if (spaceIds.length === 0) return [];
  const rows = await client.workspace.findMany({
    // private-space: this IS the helper: the private rows among them whose company's primary owner is somebody else
    where: { id: { in: [...spaceIds] }, isPrivate: true, organization: { members: { none: { userId: actorId, ...PRIMARY_OWNER_ROW, status: "ACTIVE" } } } },
    select: { id: true },
  });
  return rows.map((r) => r.id);
}

/**
 * SIGNING IN AS SOMEBODY is a way into every private space they are in. So for a person who is in one (a `WorkspaceMember`
 * row), whatever hands over their sign-in (a new password, username or e-mail, a bot's token or address) is that company's
 * primary owner's alone. True: this actor may NOT do it to this person.
 */
export async function signInIsNotTheirs(
  actorId: string,
  personId: string,
  client: Pick<Prisma.TransactionClient, "workspace" | "workspaceMember"> = db,
): Promise<boolean> {
  const held = await client.workspaceMember.findMany({ where: { userId: personId, workspace: { isPrivate: true } }, select: { workspaceId: true } });
  return (await privateSpacesNotTheirsToFill(actorId, held.map((r) => r.workspaceId), client)).length > 0;
}

/** The activity line of a change to WHO is in a private space (ids only; a space that is not private writes none). */
export const PRIVATE_MEMBERS_ACTION = "workspace.private_members_changed";

export interface PrivateMembersChange {
  added?: readonly string[];
  removed?: readonly string[];
  promoted?: readonly string[];
  demoted?: readonly string[];
}

/**
 * Every change of the people of a private space is written to the activity log: who did it, which space, who came or went.
 * Call it with every space a change touched, on the change's own transaction; only the private ones get a line.
 */
export async function logPrivateMembers(
  client: Pick<Prisma.TransactionClient, "workspace" | "auditLog">,
  input: { actorId: string | null; orgId: string; spaceIds: readonly string[]; change: PrivateMembersChange },
): Promise<void> {
  const change = Object.fromEntries(Object.entries(input.change).filter(([, ids]) => (ids?.length ?? 0) > 0)) as Record<string, string[]>;
  if (input.spaceIds.length === 0 || Object.keys(change).length === 0) return;
  const rows = await client.workspace.findMany({
    // private-space: the activity log of the private ones among the spaces just changed
    where: { id: { in: [...input.spaceIds] }, organizationId: input.orgId, isPrivate: true },
    select: { id: true },
  });
  if (rows.length === 0) return;
  await client.auditLog.createMany({
    data: rows.map((r) => ({ action: PRIVATE_MEMBERS_ACTION, actorId: input.actorId, orgId: input.orgId, target: r.id, workspaceId: r.id, meta: change })),
  });
}

/** Is this space private? (false for no space, or a space that does not exist). */
export async function isPrivateSpace(spaceId: string | null | undefined, client: Client = db): Promise<boolean> {
  if (!spaceId) return false;
  const row = await client.workspace.findUnique({ where: { id: spaceId }, select: { isPrivate: true } });
  return row?.isPrivate === true;
}

/**
 * May this person see this space, as far as PRIVACY goes? True for no space and for a space that is not private: the
 * caller's own rules (rank, membership, status) still apply. False only for a private space that is closed to them.
 */
export async function maySeeSpace(userId: string, spaceId: string | null | undefined, client: Client = db): Promise<boolean> {
  if (!spaceId) return true;
  const closed = await client.workspace.count({
    // private-space: this IS the helper: the one row, when it is private and closed to them
    where: { id: spaceId, isPrivate: true, NOT: openSpaceWhere(userId) },
  });
  return closed === 0;
}

/**
 * Of these people, the ones who may be told about something of this space: everybody for a space that is not private (or
 * for none), only its members and the primary owner for a private one. Used where a NOTICE, a push or a live event goes out.
 */
export async function audienceOfSpace<T extends string>(
  spaceId: string | null | undefined,
  userIds: readonly T[],
  client: Pick<Prisma.TransactionClient, "workspace" | "workspaceMember" | "organizationMember"> = db,
): Promise<T[]> {
  if (!spaceId || userIds.length === 0) return [...userIds];
  const space = await client.workspace.findUnique({ where: { id: spaceId }, select: { isPrivate: true, organizationId: true } });
  if (!space?.isPrivate) return [...userIds];
  const ids = [...new Set<string>(userIds)];
  const members = await client.workspaceMember.findMany({ where: { workspaceId: spaceId, userId: { in: ids } }, select: { userId: true } });
  const primary = await client.organizationMember.findMany({ where: { organizationId: space.organizationId, userId: { in: ids }, ...PRIMARY_OWNER_ROW, status: "ACTIVE" }, select: { userId: true } });
  const open = new Set([...members, ...primary].map((r) => r.userId));
  return userIds.filter((id) => open.has(id));
}
