import { z } from "zod";
import { memberCan } from "@/server/policy/actor";
import { db } from "@/server/db";
import { isBotFatherChatOf } from "@/lib/chat/botfather";
import { assertBotsMayJoin } from "@/server/chat/bot-membership";
import { ForbiddenError, NotFoundError, ValidationError, type OrgAccessContext } from "@/server/auth";
import { effectiveCapabilities } from "@/server/policy/capabilities";
import { canModerate, canPost, canRead, hasOversight, loadConversationFacts, loadOrgFacts, type ConversationFacts, type OrgFacts } from "@/server/policy/conversation";
import { emitRealtime } from "@/server/realtime/emit";
import { isSpaceAdmin } from "@/server/policy/conversation";
import { writeSystemMessage } from "@/server/chat/system";
import { forgetTypingFacts } from "@/server/chat/typing-gate";
import type { AudienceDto, ConversationDto, ConversationHeaderDto, MemberDto, MessageDto, MessagesPageDto, ReaderDto } from "@/server/chat/dto";
import { chatScope, silentOwnerIds, type ChatScope } from "@/server/chat/list";
import type { FeatureKey } from "@/lib/features";
import { presentMessage, previewOf, type Viewer } from "@/server/chat/redact";
import { messageInclude, dmStatusFor } from "@/server/chat/messages";
import { oversightReaderExists } from "@/server/chat/archive-access";
import { linkPreviewsOn } from "@/server/chat/link-preview";
import { isFeatureOn } from "@/server/services/features";
import { decorateMustRead } from "@/server/services/must-read";
import { crossViewerOf } from "@/server/chat/cross-reply";
import { canMark } from "@/server/chat/must-read-policy";
import { autoRulesOf, ruleMode } from "@/lib/tickets/auto-rules";
import { problemKindsOf } from "@/lib/tickets/problem-kinds";
import { transcriptAvailable } from "@/server/services/voice-transcript";
import { ocrAvailable } from "@/server/services/image-ocr";
import { chatAssistantOffered, conversationHasGuest } from "@/server/services/chat-assistant";
import { digestOffered } from "@/server/services/digest";
import { isAssistantChatOf } from "@/lib/chat/assistant-chat";
import { translateOffered } from "@/server/services/message-translate";
import { ASSISTANT_MENTION_ID, ASSISTANT_MENTION_NAME } from "@/lib/chat/conversation/mentions";
import { lastSeenReader } from "@/server/services/last-seen";
import { verifiedIdsAmong } from "@/server/chat/space-people";
import type { Prisma } from "@prisma/client";
import { openSpaceWhere } from "@/server/policy/private-space";

/** ---------- create topic ---------- */

/**
 * The kinds of topic the owner asked for (2026-10-25): نقاش، تنبيهات، مهام، أفكار، متابعة. A kind gives the topic
 * its mark and, for «التنبيهات», who writes there (the space's admins); both can still be set by hand.
 */
export const TOPIC_TYPES = ["DISCUSSION", "ANNOUNCEMENTS", "TASKS", "IDEAS", "FOLLOWUP"] as const;
export const TOPIC_TYPE_EMOJI: Record<(typeof TOPIC_TYPES)[number], string> = {
  DISCUSSION: "💬",
  ANNOUNCEMENTS: "📢",
  TASKS: "✅",
  IDEAS: "💡",
  FOLLOWUP: "🔁",
};

export const createTopicSchema = z.object({
  spaceId: z.string().min(1),
  title: z.string().trim().min(1, "chat.e.empty").max(120, "chat.e.too_long"),
  emoji: z.string().max(16).optional(),
  topicType: z.enum(TOPIC_TYPES).optional(),
  restricted: z.boolean().optional(),
  postingPolicy: z.enum(["ALL", "ADMINS"]).optional(),
  /** Who it is for: the whole space (none), one «مقطع» of it, or (`restricted`) the people named here. */
  teamId: z.string().min(1).nullable().optional(),
  memberIds: z.array(z.string().min(1)).max(200).optional(),
});

/** Named people must be people of the space (nobody is pulled in from outside it). */
export async function assertPeopleOfSpace(orgId: string, spaceId: string, ids: string[]): Promise<void> {
  if (!ids.length) return;
  const inSpace = await db.workspaceMember.count({
    where: { workspaceId: spaceId, userId: { in: ids }, user: { memberships: { some: { organizationId: orgId, status: "ACTIVE" } } } },
  });
  if (inSpace !== ids.length) throw new ForbiddenError("teams.member_not_in_space");
}

/** The «مقطع» must be one of the space's own (a miss reads as «not found», like everything of another space). */
/** What the «/» menu offers a person here (Q1.3, Q1.4): the kinds whose switches are on, only to staff who may post; chips of order numbers need no posting. */
async function recallOffer(orgId: string, staff: boolean, mayPost: boolean, feature: (key: FeatureKey) => Promise<boolean> = (key) => isFeatureOn(orgId, key)): Promise<{ canRecall: boolean; recallKinds: Array<"product" | "reply" | "order">; canOrderState: boolean }> {
  // the same rule as the door (`assertOrderStatusOn`): both switches AND the orders system linked and connected
  const orderOn = staff && (await feature("orderStatus")) && (await feature("omsLink")) && Boolean((await db.integration.findUnique({ where: { orgId_type: { orgId, type: "OMS" } }, select: { connected: true } }))?.connected);
  const recallOn = staff && mayPost && (await feature("quickRecall"));
  const knowledge = recallOn && (await feature("knowledgeCards"));
  const recallKinds: Array<"product" | "reply" | "order"> = [...(knowledge ? (["product", "reply"] as const) : []), ...(recallOn && orderOn ? (["order"] as const) : [])];
  return { canRecall: recallKinds.length > 0, recallKinds, canOrderState: orderOn };
}

/** «بوت فاذر»: said only of MY chat with the bot maker (one cheap look for a first message). */
async function botFatherFacts(conversationId: string, dmKey: string | null, userId: string): Promise<{ botFather?: { started: boolean }; calls?: boolean }> {
  if (!isBotFatherChatOf(dmKey, userId)) return {};
  // nobody rings a bot maker: no call button here
  return { botFather: { started: (await db.chatMessage.findFirst({ where: { conversationId }, select: { id: true } })) !== null }, calls: false };
}

/** «🎫 مشكلة» (Q1.5): the kinds of problem for staff while `autoTickets` is on, and the rules of an OPEN topic so the screen can offer «بدك تعمليها تذكرة؟» (a private conversation has none: only by hand). */
async function problemOffer(orgId: string, staff: boolean, facts: { kind: string; restricted?: boolean | null; teamId?: string | null; spaceId?: string | null }, feature: (key: FeatureKey) => Promise<boolean> = (key) => isFeatureOn(orgId, key), settingsOf?: () => Promise<unknown>): Promise<{ problemKinds?: Array<{ key: string; label: string; needsFollowUp?: boolean; needsRecording?: boolean }>; problemRules?: Array<{ id: string; type: "topic" | "content"; spaceId: string; conversationId?: string; kindKey: string; mode: "suggest" | "auto"; problemWords?: string[] }> }> {
  if (!staff || !(await feature("autoTickets"))) return {};
  const org = { settings: settingsOf ? await settingsOf() : (await db.organization.findUnique({ where: { id: orgId }, select: { settings: true } }))?.settings };
  const openTopic = facts.kind === "TOPIC" && !facts.restricted && !facts.teamId && Boolean(facts.spaceId);
  const rules = openTopic ? autoRulesOf(org?.settings).filter((r) => r.spaceId === facts.spaceId) : [];
  return {
    problemKinds: problemKindsOf(org?.settings).map((k) => ({ key: k.key, label: k.label, ...(k.needsFollowUp ? { needsFollowUp: true } : {}), ...(k.needsRecording ? { needsRecording: true } : {}) })),
    problemRules: rules.map((r) => ({ id: r.id, type: r.type, spaceId: r.spaceId, ...(r.conversationId ? { conversationId: r.conversationId } : {}), kindKey: r.kindKey, mode: ruleMode(r), ...(r.problemWords ? { problemWords: r.problemWords } : {}) })),
  };
}

async function assertTeamOfSpace(spaceId: string, teamId: string | null | undefined): Promise<void> {
  if (!teamId) return;
  const team = await db.team.findFirst({ where: { id: teamId, workspaceId: spaceId }, select: { id: true } });
  if (!team) throw new NotFoundError("teams.not_found");
}

export async function createTopic(ctx: OrgAccessContext, input: z.infer<typeof createTopicSchema>): Promise<{ id: string }> {
  // only a space admin of THIS space (or the org OWNER) opens a topic
  const org = await loadOrgFacts(ctx.userId, ctx.orgId);
  const sm = await db.workspaceMember.findUnique({
    where: { workspaceId_userId: { workspaceId: input.spaceId, userId: ctx.userId } },
    select: { role: true },
  });
  const ws = await db.workspace.findFirst({ where: { id: input.spaceId, organizationId: ctx.orgId, AND: [openSpaceWhere(ctx.userId)] }, select: { id: true } });
  if (!ws) throw new NotFoundError("chat.e.not_found");
  if (!(org?.role === "OWNER" /* oversight-ok: opening a topic is management by rank, not reading */ || isSpaceAdmin(sm?.role ?? null))) throw new ForbiddenError("chat.e.moderator_only");
  await assertTeamOfSpace(input.spaceId, input.teamId);

  // a topic for named people: they must be people of the space (nobody is pulled in from outside it)
  const restricted = input.restricted ?? false;
  const named = restricted ? [...new Set(input.memberIds ?? [])].filter((id) => id !== ctx.userId) : [];
  await assertPeopleOfSpace(ctx.orgId, input.spaceId, named);
  await assertBotsMayJoin(db, ctx.orgId, named, []);

  const topicType = input.topicType ?? "DISCUSSION";
  const topic = await db.$transaction(async (tx) => {
    const t = await tx.conversation.create({
      data: {
        orgId: ctx.orgId,
        spaceId: input.spaceId,
        kind: "TOPIC",
        title: input.title,
        emoji: input.emoji ?? TOPIC_TYPE_EMOJI[topicType],
        topicType,
        restricted,
        teamId: input.teamId ?? null,
        // «التنبيهات»: the space's admins write, everybody reads (unless set otherwise)
        postingPolicy: input.postingPolicy ?? (topicType === "ANNOUNCEMENTS" ? "ADMINS" : "ALL"),
        // the creator is in their own topic, and so are the people it was opened for
        members: { create: [{ userId: ctx.userId }, ...named.map((userId) => ({ userId }))] },
      },
      select: { id: true },
    });
    await emitRealtime(tx, ctx.orgId, "conversation.changed", { spaceId: input.spaceId });
    return t;
  });
  return { id: topic.id };
}

/** ---------- settings (space admins / owner only) ---------- */

export const updateTopicSchema = z.object({
  title: z.string().trim().min(1).max(120).optional(),
  emoji: z.string().max(16).nullable().optional(),
  topicType: z.enum(TOPIC_TYPES).optional(),
  restricted: z.boolean().optional(),
  postingPolicy: z.enum(["ALL", "ADMINS"]).optional(),
  /** Move the topic to a «مقطع» of its space, or back to the whole space (null). */
  teamId: z.string().min(1).nullable().optional(),
  /** With `restricted: true`: exactly who the topic is for (the one changing it stays in). */
  memberIds: z.array(z.string().min(1)).max(200).optional(),
});

export async function updateTopic(ctx: OrgAccessContext, conversationId: string, input: z.infer<typeof updateTopicSchema>): Promise<void> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canModerate(facts, org)) throw new ForbiddenError("chat.e.moderator_only");
  if (input.teamId !== undefined && facts.spaceId) await assertTeamOfSpace(facts.spaceId, input.teamId);
  // «ناس محددين»: the people it is for are exactly the ones named (and the one changing it)
  const { memberIds, ...fields } = input;
  const named = fields.restricted && memberIds ? [...new Set([...memberIds, ctx.userId])] : null;
  if (named && facts.spaceId) await assertPeopleOfSpace(ctx.orgId, facts.spaceId, named.filter((id) => id !== ctx.userId));
  if (named) await assertBotsMayJoin(db, ctx.orgId, named, [conversationId]);
  await db.$transaction(async (tx) => {
    await tx.conversation.update({ where: { id: conversationId }, data: { ...fields } });
    if (named) {
      await tx.conversationMember.deleteMany({ where: { conversationId, userId: { notIn: named } } });
      await tx.conversationMember.createMany({ data: named.map((userId) => ({ conversationId, userId })), skipDuplicates: true });
    }
    await emitRealtime(tx, ctx.orgId, "conversation.changed", { conversationId, spaceId: facts.spaceId ?? undefined });
  });
}

/** ---------- join / leave ---------- */

export async function joinTopic(ctx: OrgAccessContext, conversationId: string): Promise<{ joined: boolean }> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canRead(facts, org)) throw new NotFoundError("chat.e.not_found");
  if (facts.viewerIsMember) return { joined: true };
  if (org.role === "GUEST" && facts.topicType === "ANNOUNCEMENTS") throw new ForbiddenError("chat.e.guest_read_only");
  await db.$transaction(async (tx) => {
    await tx.conversationMember.create({ data: { conversationId, userId: ctx.userId } });
    await writeSystemMessage(tx, { orgId: ctx.orgId, conversationId, authorId: ctx.userId, k: "join", spaceId: facts.spaceId });
    await emitRealtime(tx, ctx.orgId, "membership.changed", { conversationId, userId: ctx.userId, spaceId: facts.spaceId ?? undefined });
  });
  return { joined: true };
}

export async function leaveTopic(ctx: OrgAccessContext, conversationId: string): Promise<void> {
  const { facts } = await guardTopic(ctx, conversationId);
  if (!facts.viewerIsMember) throw new NotFoundError("chat.e.not_found");
  await db.$transaction(async (tx) => {
    await tx.conversationMember.delete({ where: { conversationId_userId: { conversationId, userId: ctx.userId } } });
    await emitRealtime(tx, ctx.orgId, "membership.changed", { conversationId, userId: ctx.userId, spaceId: facts.spaceId ?? undefined });
  });
  forgetTypingFacts(ctx.userId, conversationId); // C1.8: typing ends at once, not after the 30 s the memory keeps
}

/** ---------- add / remove member (space admins + owner; restricted topics only) ---------- */

export async function addMember(ctx: OrgAccessContext, conversationId: string, userId: string): Promise<void> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canModerate(facts, org)) throw new ForbiddenError("chat.e.moderator_only");
  const target = await db.organizationMember.findUnique({
    where: { organizationId_userId: { organizationId: ctx.orgId, userId } },
    select: { status: true },
  });
  if (!target || target.status !== "ACTIVE") throw new NotFoundError("chat.e.not_found");
  await assertBotsMayJoin(db, ctx.orgId, [userId], [conversationId]);
  await db.$transaction(async (tx) => {
    await tx.conversationMember.upsert({
      where: { conversationId_userId: { conversationId, userId } },
      create: { conversationId, userId },
      update: {},
    });
    await emitRealtime(tx, ctx.orgId, "membership.changed", { conversationId, userId, spaceId: facts.spaceId ?? undefined });
  });
}

export async function removeMember(ctx: OrgAccessContext, conversationId: string, userId: string): Promise<void> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canModerate(facts, org)) throw new ForbiddenError("chat.e.moderator_only");
  await db.$transaction(async (tx) => {
    const { count } = await tx.conversationMember.deleteMany({ where: { conversationId, userId } });
    // nothing to tell when nobody was in it: the sync feed trusts a `membership.changed` about a person as «they had a place here»
    if (count > 0) await emitRealtime(tx, ctx.orgId, "membership.changed", { conversationId, userId, spaceId: facts.spaceId ?? undefined });
  });
  forgetTypingFacts(userId, conversationId); // C1.8: typing ends at once, not after the 30 s the memory keeps
}

/** ---------- close / reopen (space admins + owner) ---------- */

export async function setTopicClosed(ctx: OrgAccessContext, conversationId: string, closed: boolean): Promise<void> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canModerate(facts, org)) throw new ForbiddenError("chat.e.moderator_only");
  // an archived topic stays read-only until it is brought back from «المؤرشفة»
  if (!closed && (await db.conversation.findUnique({ where: { id: conversationId }, select: { archivedAt: true } }))?.archivedAt) {
    throw new TopicConflictError("chat.topic_archived");
  }
  await db.$transaction(async (tx) => {
    await tx.conversation.update({ where: { id: conversationId }, data: { closedAt: closed ? new Date() : null } });
    await writeSystemMessage(tx, { orgId: ctx.orgId, conversationId, authorId: ctx.userId, k: closed ? "close" : "reopen", spaceId: facts.spaceId });
    await emitRealtime(tx, ctx.orgId, "conversation.changed", { conversationId, spaceId: facts.spaceId ?? undefined });
  });
}

/**
 * ---------- archive / pin / delete (space admins + owner) ----------
 * The owner's ask (2026-10-25): a topic can be closed, pinned on top, and deleted. A topic people wrote in is never
 * deleted (their words would go with it): it is ARCHIVED instead — out of the list, read-only, found by the space's
 * managers under «المؤرشفة» and brought back from there. Only a topic nobody wrote in is deleted, and never one the
 * system made (a space's «عام» and «التنبيهات», «الشركة»'s topics).
 */

/** A topic that cannot go as asked (somebody wrote in it): 409, the route says so. */
export class TopicConflictError extends Error {
  constructor(msg: string) {
    super(msg);
    this.name = "TopicConflictError";
  }
}

export async function setTopicArchived(ctx: OrgAccessContext, conversationId: string, archived: boolean): Promise<void> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canModerate(facts, org)) throw new ForbiddenError("chat.e.moderator_only");
  await db.$transaction(async (tx) => {
    // archived is read-only (closed); brought back, it opens again
    await tx.conversation.update({
      where: { id: conversationId },
      data: archived ? { archivedAt: new Date(), closedAt: new Date(), pinnedAt: null } : { archivedAt: null, closedAt: null },
    });
    await emitRealtime(tx, ctx.orgId, "conversation.changed", { conversationId, spaceId: facts.spaceId ?? undefined });
  });
}

export async function setTopicPinned(ctx: OrgAccessContext, conversationId: string, pinned: boolean): Promise<void> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canModerate(facts, org)) throw new ForbiddenError("chat.e.moderator_only");
  await db.$transaction(async (tx) => {
    await tx.conversation.update({ where: { id: conversationId }, data: { pinnedAt: pinned ? new Date() : null } });
    await emitRealtime(tx, ctx.orgId, "conversation.changed", { conversationId, spaceId: facts.spaceId ?? undefined });
  });
}

export async function deleteTopic(ctx: OrgAccessContext, conversationId: string): Promise<void> {
  const { facts, org } = await guardTopic(ctx, conversationId);
  if (!canModerate(facts, org)) throw new ForbiddenError("chat.e.moderator_only");
  const conv = await db.conversation.findUniqueOrThrow({ where: { id: conversationId }, select: { systemKey: true } });
  if (conv.systemKey) throw new ForbiddenError("chat.topic_system");
  // somebody wrote here: archive it instead (system lines «انضم»، «ثبّت» are not somebody's words)
  if ((await db.chatMessage.count({ where: { conversationId, kind: { not: "SYSTEM" } } })) > 0) {
    throw new TopicConflictError("chat.topic_has_messages");
  }
  await db.$transaction(async (tx) => {
    await tx.conversation.delete({ where: { id: conversationId } });
    // C3w.1: the sync feed's `removed` needs the id (the hub drops a frame that names a conversation that is gone, so the space-only event below is what wakes the other tabs)
    await emitRealtime(tx, ctx.orgId, "conversation.changed", { conversationId, spaceId: facts.spaceId ?? undefined });
    await emitRealtime(tx, ctx.orgId, "conversation.changed", { spaceId: facts.spaceId ?? undefined });
  });
}

/** ---------- pagination + detail ---------- */

const PAGE = 50;

/**
 * The detail page of one conversation for one viewer: the newest `limit` messages, the ones before `before`, or the
 * ones around `around` (a search hit: half older, half newer, the message itself among them).
 */
export async function conversationDetail(
  ctx: OrgAccessContext,
  conversationId: string,
  opts: { before?: string; around?: string; limit?: number } = {},
): Promise<ConversationDto> {
  const facts = await loadConversationFacts(ctx.userId, conversationId);
  // another company's conversation does not exist for this viewer, whatever their rank at home
  if (!facts || facts.orgId !== ctx.orgId) throw new NotFoundError("chat.e.not_found");
  const org = await loadOrgFacts(ctx.userId, ctx.orgId);
  if (!canRead(facts, org)) throw new NotFoundError("chat.e.not_found");

  const limit = Math.min(Math.max(opts.limit ?? PAGE, 1), PAGE);
  const where: Prisma.ChatMessageWhereInput = { conversationId };
  // Paging is by (createdAt, id): two messages written in the same instant are ordered by id, so a page boundary can fall between
  // them and neither is skipped nor shown twice (F0.8). `before` is a message's id.
  if (opts.before) {
    const anchor = await db.chatMessage.findFirst({ where: { id: opts.before, conversationId }, select: { id: true, createdAt: true } });
    if (!anchor) throw new NotFoundError("chat.e.not_found");
    where.OR = [{ createdAt: { lt: anchor.createdAt } }, { createdAt: anchor.createdAt, id: { lt: anchor.id } }];
  }

  // around one message: its newer half (oldest first, turned round below), then it and its older half
  let newer: Awaited<ReturnType<typeof newerThan>> = [];
  let olderLimit = limit;
  async function newerThan(at: Date, anchorId: string, take: number) {
    return db.chatMessage.findMany({
      where: { conversationId, OR: [{ createdAt: { gt: at } }, { createdAt: at, id: { gt: anchorId } }] },
      orderBy: [{ createdAt: "asc" }, { id: "asc" }],
      take,
      include: messageInclude(),
    });
  }
  if (opts.around) {
    const anchor = await db.chatMessage.findFirst({ where: { id: opts.around, conversationId }, select: { id: true, createdAt: true } });
    if (!anchor) throw new NotFoundError("chat.e.not_found");
    olderLimit = limit - Math.floor(limit / 2);
    newer = await newerThan(anchor.createdAt, anchor.id, Math.floor(limit / 2));
    where.OR = [{ createdAt: { lt: anchor.createdAt } }, { createdAt: anchor.createdAt, id: { lte: anchor.id } }];
  }

  const [older, conv] = await Promise.all([
    db.chatMessage.findMany({
      where,
      orderBy: [{ createdAt: "desc" }, { id: "desc" }],
      take: olderLimit + 1, // one extra: is there an older page?
      include: messageInclude(),
    }),
    db.conversation.findUnique({
      where: { id: conversationId },
      include: {
        space: { select: { id: true, name: true, organizationId: true } },
        members: {
          // a suspended or offboarded person is nobody: their leftover row is not shown among the members
          // (nor as a reader) — the same rule the policy applies to reading
          where: { user: { memberships: { some: { organizationId: ctx.orgId, status: "ACTIVE" } } } },
          include: { user: { select: { id: true, name: true, avatarUrl: true } } },
          orderBy: { joinedAt: "asc" },
        },
      },
    }),
  ]);
  if (!conv) throw new NotFoundError("chat.e.not_found");

  const hasOlder = older.length > olderLimit;
  const page = [...newer.reverse(), ...older.slice(0, olderLimit)];

  // who is online, for the member pills
  const { onlineUserIds } = await import("@/server/realtime/presence");
  const online = new Set(await onlineUserIds(ctx.orgId));

  const canModerateHere = canModerate(facts, org!);
  const silent = hasOversight(org); // reading with no row of his own: the capability archive.view, never the rank
  const viewer: Viewer = { userId: ctx.userId, role: org!.role, oversight: silent, canModerateHere, isMember: facts.viewerIsMember, canPost: canPost(facts, org!, { ownerJoined: facts.viewerIsMember }), linkPreviews: await linkPreviewsOn(ctx.orgId), ...(page.some((m) => m.kind === "CHECKLIST") ? { checklists: await isFeatureOn(ctx.orgId, "chatChecklists") } : {}), ...(await crossViewerOf(ctx.userId, ctx.orgId, org!, page)) };
  const hideOwnerOnline = await isFeatureOn(ctx.orgId, "ownerHiddenOnline");

  // the OWNER's reading is silent: his read mark never shows, in ticks or reader avatars
  const ownerIds = new Set(
    (
      await db.organizationMember.findMany({ // all-statuses: the owner's silence holds whatever his status
        // oversight-ok: whose read marks are hidden — the OWNER rank who still holds archive.view (filtered below)
        where: { organizationId: ctx.orgId, role: "OWNER", userId: { in: conv.members.map((m) => m.userId) } },
        select: { userId: true, role: true, capabilities: true, revokedCapabilities: true, primaryOwner: true },
      })
    )
      // a partner whose archive.view was taken away is a normal participant: his reading shows like anybody's
      .filter((o) => effectiveCapabilities(o).has("archive.view"))
      .map((o) => o.userId),
  );
  // «إخفاء المالك من متصل»: the owner does not light up for anybody but himself
  if (hideOwnerOnline) for (const id of ownerIds) if (id !== ctx.userId) online.delete(id);

  // DM ticks: the OTHER person's marks decide my own messages' status
  let otherMember: { lastDeliveredAt: Date | null; lastReadAt: Date | null } | null = null;
  if (facts.kind === "DM") {
    const other = conv.members.find((m) => m.userId !== ctx.userId) ?? null;
    otherMember = other && ownerIds.has(other.userId) ? { lastDeliveredAt: other.lastDeliveredAt, lastReadAt: null } : other;
  }

  const messages: MessageDto[] = page.map((row) =>
    presentMessage(
      row as never,
      viewer,
      facts.kind === "DM" && row.authorId === ctx.userId ? dmStatusFor(otherMember, row.createdAt) : undefined,
    ),
  );
  // «لازم ينقرأ»: the count and the viewer's own state, for the messages of this page that must be read
  await decorateMustRead(ctx, facts, org!, conversationId, page as never, messages);

  const members: MemberDto[] = conv.members.map((m) => ({
    id: m.userId,
    name: m.user.name,
    online: online.has(m.userId),
    role: m.role,
    avatarUrl: m.user.avatarUrl,
  }));

  // «آخر ظهور» of the OTHER person of a private chat, for the line under the name (a DM only, and only for one of its two
  // people: the owner reading a DM in oversight is not the peer of anybody there). Left out (key absent) when the company's
  // switch is off or the viewer is not told anything (a guest); null when it is unknown or hidden (services/last-seen.ts).
  let peerSeen: { peerLastSeenAt?: string | null; timeZone?: string } = {};
  if (facts.kind === "DM" && facts.viewerIsMember) {
    const peer = conv.members.find((m) => m.userId !== ctx.userId);
    const reader = await lastSeenReader(ctx.orgId, ctx.userId);
    if (peer && reader.enabled) {
      const row = await db.organizationMember.findUnique({
        // all-statuses: the reader answers null for anybody who is not ACTIVE
        where: { organizationId_userId: { organizationId: ctx.orgId, userId: peer.userId } },
        select: { userId: true, role: true, status: true, lastSeenAt: true, hideLastSeen: true },
      });
      if (row) peerSeen = { peerLastSeenAt: reader.read(row) ?? null, timeZone: reader.timeZone };
    }
  }

  // who the composer offers for «@»: the topic's audience (a guest gets the rows only; never the space's people)
  const mentionables: MemberDto[] =
    org!.role === "GUEST"
      ? members
      : [
          ...(await mentionablesOf(ctx.orgId, facts, conv.spaceId ?? null, members, online)),
          // «@المساعد»: only where the company's switch is on and the owner's key is saved (src/server/services/chat-assistant.ts); never for a guest
          ...((await chatAssistantOffered(ctx.orgId)) ? [{ id: ASSISTANT_MENTION_ID, name: ASSISTANT_MENTION_NAME, online: false, role: "AI" }] : []),
        ];
  // «إشارة التوثيق» (S5.5): one query for every person listed here; a guest is told nothing, and the company's switch off means no badge
  if (org!.role !== "GUEST" && (await isFeatureOn(ctx.orgId, "verifiedBadge"))) {
    const verified = await verifiedIdsAmong(ctx.orgId, [...members, ...mentionables].map((m) => m.id));
    for (const m of [...members, ...mentionables]) if (verified.has(m.id)) m.verified = true;
  }

  const title =
    facts.kind === "DM"
      ? (conv.members.find((m) => m.userId !== ctx.userId)?.user.name ?? conv.title ?? "")
      : (conv.title ?? "");

  return {
    id: conv.id,
    kind: facts.kind,
    title,
    emoji: conv.emoji,
    topicType: conv.topicType as ConversationDto["topicType"],
    postingPolicy: conv.postingPolicy as ConversationDto["postingPolicy"],
    restricted: conv.restricted,
    teamId: conv.teamId,
    // P0.4: a private conversation tells its people whether somebody outside it may read it silently
    ...(facts.kind !== "TOPIC" || conv.restricted || conv.teamId
      ? { oversightNotice: await oversightReaderExists(ctx.orgId, conv.members.map((m) => m.userId)) }
      : {}),
    closed: !!conv.closedAt,
    pinned: !!conv.pinnedAt,
    archived: !!conv.archivedAt,
    space: conv.space ? { id: conv.space.id, name: conv.space.name, hasExternal: false } : null,
    ...peerSeen,
    me: {
      canPost: canPost(facts, org!, { ownerJoined: facts.viewerIsMember }),
      canModerate: canModerateHere,
      muted: !!(facts.mutedUntil && facts.mutedUntil > new Date()),
      oversight: silent && !facts.viewerIsMember,
      // a topic only (a DM is never his to enter), and not a closed one (it takes no messages)
      canJoin: silent && !facts.viewerIsMember && facts.kind === "TOPIC" && !conv.closedAt,
      canMakeWork: org!.role !== "GUEST" && !(silent && !facts.viewerIsMember),
      canCall: (await memberCan(ctx, "calls.edit", { spaceGuestsPass: true })) === true,
      canMakeTask: (await memberCan(ctx, "tasks.edit")) === true,
      canMakeTicket: (await memberCan(ctx, "tickets.edit")) === true,
      // «ذكّرني» on a message: the company's switch, and never in silent oversight (a reminder is his own trace; he joins first)
      canRemind: !(silent && !facts.viewerIsMember) && (await isFeatureOn(ctx.orgId, "reminders")),
      // «ترجم» on a text message: the switches, a ready model, staff only, and no guest among the conversation's people (src/server/services/message-translate.ts)
      canTranslate: await translateOffered({ orgId: ctx.orgId, role: org!.role, facts, conversationId }),
      canMentionAll: facts.kind === "TOPIC" && org!.role !== "GUEST" && canPost(facts, org!, { ownerJoined: facts.viewerIsMember }),
      canPoll: facts.kind === "TOPIC" && org!.role !== "GUEST" && canPost(facts, org!, { ownerJoined: facts.viewerIsMember }),
      // «قائمة مهام» (C3c.1): any conversation where a non-guest may post, while the company's switch is on
      canChecklist: org!.role !== "GUEST" && canPost(facts, org!, { ownerJoined: facts.viewerIsMember }) && (await isFeatureOn(ctx.orgId, "chatChecklists")),
      // «مقال»: the same people, while the company's `chatArticles` switch is on
      canArticle: org!.role !== "GUEST" && canPost(facts, org!, { ownerJoined: facts.viewerIsMember }) && (await isFeatureOn(ctx.orgId, "chatArticles")),
      // «/» (Q1.3): staff who may post here, while the two switches are on (the doors decide again)
      // (not in «بوت فاذر»'s chat: «/» there is the bot maker's own menu)
      ...(await recallOffer(ctx.orgId, org!.role !== "GUEST", !isBotFatherChatOf(conv.dmKey, ctx.userId) && canPost(facts, org!, { ownerJoined: facts.viewerIsMember }))),
      ...(await problemOffer(ctx.orgId, org!.role !== "GUEST", facts)),
      orderHints: org!.role !== "GUEST" && (await isFeatureOn(ctx.orgId, "orderTemplateHint")),
      canMustRead: org!.role !== "GUEST" && (await isFeatureOn(ctx.orgId, "mustRead")) && (await canMark(ctx, facts, org!)),
      id: ctx.userId,
    },
    pinnedMessages: (
      await db.chatMessage.findMany({
        where: { conversationId, pinned: true, deletedAt: null, kind: { not: "SYSTEM" } },
        orderBy: { createdAt: "desc" },
        take: 20,
        select: { id: true, body: true, deletedAt: true, author: { select: { name: true } } },
      })
    ).map((m) => ({ id: m.id, authorName: m.author.name, preview: previewOf(m.body, m.deletedAt) })),
    members,
    mentionables,
    messages: messages.reverse(), // oldest first in the payload
    // topics and groups: each person's avatar sits under the last message they read (DMs have ticks)
    readers:
      facts.kind === "DM"
        ? []
        : readersOf(
            page,
            conv.members.filter((m) => m.userId !== ctx.userId && !ownerIds.has(m.userId)).map((m) => ({ userId: m.userId, name: m.user.name, avatarUrl: m.user.avatarUrl, lastReadAt: m.lastReadAt })),
          ),
    oldestId: hasOlder ? (messages[0]?.id ?? null) : null,
    // the company's switch, so the log draws the shape it is set to (the words of a message never change)
    chatBubbles: await isFeatureOn(ctx.orgId, "chatBubbles"),
    chatOutbox: await isFeatureOn(ctx.orgId, "chatOutbox"),
    linkPreviews: viewer.linkPreviews === true,
    calls: await isFeatureOn(ctx.orgId, "calls"),
    whiteboard: await isFeatureOn(ctx.orgId, "whiteboard"),
    voiceNotes: await isFeatureOn(ctx.orgId, "voiceNotes"),
    videoNotes: (await isFeatureOn(ctx.orgId, "videoNotes")) && (await isFeatureOn(ctx.orgId, "voiceNotes")),
    voiceTranscript: await transcriptAvailable(ctx.orgId),
    voiceTelegram: await isFeatureOn(ctx.orgId, "voiceTelegram"),
    voiceLiveText: (await isFeatureOn(ctx.orgId, "voiceLiveText")) && (await isFeatureOn(ctx.orgId, "voiceNotes")),
    // a picture of a conversation a guest can reach is never read by a model: no button there
    imageOcr: (await ocrAvailable(ctx.orgId)) && ctx.orgRole !== "GUEST" && !(await conversationHasGuest(facts, conversationId, ctx.orgId)),
    // «لخّصلي»: a topic only (never a private chat or somebody's conversation with the assistant), never for a partner, while «شو فاتني؟» is offered
    // the owner in his OWN conversation with the assistant: the call button rings the assistant (only while the guide, which owns the voice call, is on)
    assistantCall: org!.role === "OWNER" /* oversight-ok: the owner's own assistant, not reading */ && isAssistantChatOf(conv.dmKey, ctx.userId) && (await isFeatureOn(ctx.orgId, "siteGuide")) && (await isFeatureOn(ctx.orgId, "ownerAssistant")),
    digest: org!.role !== "GUEST" && facts.kind === "TOPIC" && conv.dmKey === null && (await digestOffered(ctx.orgId)),
    tgLook: await isFeatureOn(ctx.orgId, "tgLook"),
    ...(await botFatherFacts(conversationId, conv.dmKey, ctx.userId)),
  };
}

/**
 * Who read up to where: for each person, the newest message on the page that they have read (a
 * system line or a deleted message is no place for an avatar). A person whose mark is older than
 * the whole page, or who never read, has no avatar here. The caller leaves out the viewer and the OWNER.
 */
export function readersOf(
  page: { id: string; createdAt: Date; kind: string; deletedAt: Date | null }[],
  people: { userId: string; name: string; avatarUrl?: string | null; lastReadAt: Date }[],
): ReaderDto[] {
  const visible = page.filter((m) => m.kind !== "SYSTEM" && !m.deletedAt);
  const out: ReaderDto[] = [];
  for (const p of people) {
    // `page` is newest first: the first one at or before the mark is the newest they read
    const at = visible.find((m) => m.createdAt <= p.lastReadAt);
    if (at) out.push({ userId: p.userId, name: p.name, messageId: at.id, readAt: p.lastReadAt.toISOString(), ...(p.avatarUrl ? { avatarUrl: p.avatarUrl } : {}) });
  }
  return out;
}

/**
 * Shared guard of every topic action: the conversation exists, is of this org, IS A TOPIC, and
 * facts/org are non-null. A DM or a group is not a topic: joining it, adding or removing its people,
 * renaming or closing it through these doors is "not found" (spec: never someone else's DM).
 */
export async function guardTopic(ctx: OrgAccessContext, conversationId: string) {
  const [facts, org] = await Promise.all([
    loadConversationFacts(ctx.userId, conversationId),
    loadOrgFacts(ctx.userId, ctx.orgId),
  ]);
  if (!facts || !org || facts.orgId !== ctx.orgId || facts.kind !== "TOPIC") throw new NotFoundError("chat.e.not_found");
  return { facts, org };
}


/**
 * The people the composer offers for «@»: whoever the topic reaches. An open topic reaches its whole space, and
 * a space member who never opened the topic has no row in it, so the rows alone would leave them out of the list.
 * A restricted topic, a DM and a group reach their own rows. The OWNER is offered only when he is one of them.
 * A GUEST is never given the space's people (no staff directory, no pictures): the caller passes them the rows only.
 */
async function mentionablesOf(
  orgId: string,
  facts: ConversationFacts,
  spaceId: string | null,
  rows: MemberDto[],
  online: Set<string>,
): Promise<MemberDto[]> {
  if (facts.kind !== "TOPIC" || facts.restricted || !spaceId) return rows;
  const spaceRows = await db.workspaceMember.findMany({
    where: { workspaceId: spaceId, user: { memberships: { some: { organizationId: orgId, status: "ACTIVE" } } } },
    select: { role: true, user: { select: { id: true, name: true, avatarUrl: true } } },
  });
  const seen = new Set(rows.map((m) => m.id));
  const extra: MemberDto[] = spaceRows
    .filter((m) => !seen.has(m.user.id))
    .map((m) => ({ id: m.user.id, name: m.user.name, online: online.has(m.user.id), role: m.role, avatarUrl: m.user.avatarUrl }));
  return [...rows, ...extra];
}


/**
 * ---------- C1.2: the header and the pages, split from `conversationDetail` ----------
 * `conversationDetail` (the old screen, the Android app) is left exactly as it was. These two answer the new screens: the header
 * (everything about the conversation, no messages, no member list) and one window of messages (cursor `(createdAt, id)`). Both read
 * the company's settings ONCE for the request (`chatScope`) and run what does not depend on each other together.
 */

/** The conversation exists in this company and the person reads it. A guest has topics only. Always «not found» for anything unreadable. */
async function openConversation(ctx: OrgAccessContext, conversationId: string, scope: ChatScope): Promise<{ facts: ConversationFacts; org: OrgFacts }> {
  const [facts, org] = await Promise.all([loadConversationFacts(ctx.userId, conversationId), scope.org()]);
  if (!facts || !org || facts.orgId !== ctx.orgId || !canRead(facts, org)) throw new NotFoundError("chat.e.not_found");
  if (org.role === "GUEST" && facts.kind !== "TOPIC") throw new ForbiddenError("chat.guest_forbidden");
  return { facts, org };
}

export async function conversationHeader(ctx: OrgAccessContext, conversationId: string): Promise<ConversationHeaderDto> {
  const scope = chatScope(ctx);
  const { facts, org } = await openConversation(ctx, conversationId, scope);
  const staff = org.role !== "GUEST";
  const silent = hasOversight(org); // reading with no row of his own: the capability archive.view, never the rank
  const joined = facts.viewerIsMember;
  const mayPost = canPost(facts, org, { ownerJoined: joined });
  const canModerateHere = canModerate(facts, org);
  const feature = (key: FeatureKey) => scope.feature(key);

  const [conv, pinned, audienceCount, caps] = await Promise.all([
    db.conversation.findUnique({
      where: { id: conversationId },
      include: {
        space: { select: { id: true, name: true } },
        // a suspended or offboarded person is nobody: their leftover row is not counted among the people (the policy's own rule)
        members: { where: { user: { memberships: { some: { organizationId: ctx.orgId, status: "ACTIVE" } } } }, select: { userId: true, user: { select: { id: true, name: true, avatarUrl: true } } }, orderBy: { joinedAt: "asc" } },
      },
    }),
    db.chatMessage.findMany({
      where: { conversationId, pinned: true, deletedAt: null, kind: { not: "SYSTEM" } },
      orderBy: { createdAt: "desc" },
      take: 20,
      select: { id: true, body: true, deletedAt: true, author: { select: { name: true } } },
    }),
    // an open topic reaches its whole space, a «مقطع»'s topic its team; a restricted topic, a group and a private chat count their own rows below
    facts.kind === "TOPIC" && !facts.restricted && facts.spaceId
      ? facts.teamId
        ? db.teamMember.count({ where: { teamId: facts.teamId, user: { memberships: { some: { organizationId: ctx.orgId, status: "ACTIVE" } } } } })
        : db.workspaceMember.count({ where: { workspaceId: facts.spaceId, user: { memberships: { some: { organizationId: ctx.orgId, status: "ACTIVE" } } } } })
      : Promise.resolve(null),
    Promise.all([scope.can("calls.edit", { spaceGuestsPass: true }), scope.can("tasks.edit"), scope.can("tickets.edit"), scope.can("announce.send")]),
  ]);
  if (!conv) throw new NotFoundError("chat.e.not_found");
  const [canCall, canMakeTask, canMakeTicket, canAnnounce] = caps;
  const peerRow = facts.kind === "DM" ? (conv.members.find((m) => m.userId !== ctx.userId) ?? null) : null;
  // «إشارة التوثيق» (S5.5): the other person of a private chat, one small query, only while the company's switch is on and never for a guest
  const peerVerified = peerRow && staff && (await feature("verifiedBadge")) ? (await verifiedIdsAmong(ctx.orgId, [peerRow.userId])).has(peerRow.userId) : false;

  // «آخر ظهور» of the OTHER person of a private chat (a DM only, and only for one of its two people); same rule as the old detail
  let peerSeen: { peerLastSeenAt?: string | null; timeZone?: string } = {};
  if (facts.kind === "DM" && facts.viewerIsMember && peerRow && (await feature("lastSeen"))) {
    const reader = await lastSeenReader(ctx.orgId, ctx.userId);
    if (reader.enabled) {
      const row = await db.organizationMember.findUnique({
        // all-statuses: the reader answers null for anybody who is not ACTIVE
        where: { organizationId_userId: { organizationId: ctx.orgId, userId: peerRow.userId } },
        select: { userId: true, role: true, status: true, lastSeenAt: true, hideLastSeen: true },
      });
      if (row) peerSeen = { peerLastSeenAt: reader.read(row) ?? null, timeZone: reader.timeZone };
    }
  }

  // the switches: ONE read of the settings. A service that decides "is it offered" by itself (a ready model, a service address) is asked only
  // while its own switches are on, so a company that never turned them on pays no read for them.
  const [chatBubbles, chatOutbox, chatFormatting, chatAlbums, silentSend, scheduledOn, calls, whiteboard, voiceNotes, reminders, voiceTranscriptOn, imageOcrOn, translateOn, digestOn, siteGuide, hintOn, mustReadOn, zakiEmojis, checklistsOn, voiceTelegram, liveTextOn, videoNotesOn] = await Promise.all([
    feature("chatBubbles"),
    feature("chatOutbox"),
    feature("chatFormatting"),
    feature("chatAlbums"),
    feature("chatSilentSend"),
    feature("chatScheduled"),
    feature("calls"),
    feature("whiteboard"),
    feature("voiceNotes"),
    feature("reminders"),
    feature("voiceTranscript"),
    feature("imageOcr"),
    Promise.all([feature("messageTranslate"), feature("ownerAssistant"), feature("chatAssistant")]).then((f) => f.every(Boolean)),
    Promise.all([feature("morningDigest"), feature("ownerAssistant"), feature("chatAssistant")]).then((f) => f.every(Boolean)),
    feature("siteGuide"),
    feature("orderTemplateHint"),
    feature("mustRead"),
    feature("zakiEmojis"),
    feature("chatChecklists"),
    feature("voiceTelegram"),
    feature("voiceLiveText"),
    feature("videoNotes"),
  ]);
  const [replyElsewhere, editMedia, pollExtras, articlesOn] = await Promise.all([feature("chatReplyElsewhere"), feature("chatEditMedia"), feature("chatPollExtras"), feature("chatArticles")]);
  const hidden = silent && !joined;
  // «صور متحركة» and «إرسال الموقع»: parts of the new chat screen, each with its own switch (the doors decide again)
  const [gifsSwitch, locationSwitch, newScreen] = await Promise.all([feature("chatGifs"), feature("chatLocation"), feature("chatLayoutV2")]);
  // «جدول الإرسال» (C3c.3): the person's OWN waiting messages here, asked only where they may use it (the switch is on and they may write; the silent eye cannot schedule)
  const scheduled = scheduledOn && mayPost ? await db.scheduledChatMessage.count({ where: { conversationId, authorId: ctx.userId, orgId: ctx.orgId, status: { in: ["PENDING", "FAILED"] } } }) : undefined;
  const [recall, problem, canTranslate, hasGuest] = await Promise.all([
    recallOffer(ctx.orgId, staff, mayPost && !isBotFatherChatOf(conv.dmKey, ctx.userId), feature),
    problemOffer(ctx.orgId, staff, facts, feature, () => scope.settings()),
    translateOn ? translateOffered({ orgId: ctx.orgId, role: org.role, facts, conversationId }) : Promise.resolve(false),
    imageOcrOn && staff ? conversationHasGuest(facts, conversationId, ctx.orgId) : Promise.resolve(true),
  ]);
  const voiceTranscript = voiceTranscriptOn && (await transcriptAvailable(ctx.orgId));
  const imageOcr = imageOcrOn && staff && !hasGuest && (await ocrAvailable(ctx.orgId));
  const digest = digestOn && staff && facts.kind === "TOPIC" && conv.dmKey === null && (await digestOffered(ctx.orgId));

  const memberCount = facts.kind === "DM" ? 2 : (audienceCount ?? conv.members.length);
  const audience: AudienceDto =
    facts.kind === "DM"
      ? { type: "PAIR", count: 2 }
      : facts.kind === "GROUP"
        ? { type: "GROUP", count: conv.members.length }
        : facts.restricted
          ? { type: "PEOPLE", count: conv.members.length }
          : facts.teamId
            ? { type: "TEAM", count: memberCount }
            : { type: "SPACE", count: memberCount };

  return {
    id: conv.id,
    kind: facts.kind,
    title: facts.kind === "DM" ? (peerRow?.user.name ?? conv.title ?? "") : (conv.title ?? ""),
    emoji: conv.emoji,
    topicType: conv.topicType as ConversationDto["topicType"],
    postingPolicy: conv.postingPolicy as ConversationDto["postingPolicy"],
    restricted: conv.restricted,
    teamId: conv.teamId,
    // P0.4: a private conversation tells its people whether somebody outside it may read it silently
    ...(facts.kind !== "TOPIC" || conv.restricted || conv.teamId ? { oversightNotice: await oversightReaderExists(ctx.orgId, conv.members.map((m) => m.userId)) } : {}),
    closed: !!conv.closedAt,
    pinned: !!conv.pinnedAt,
    archived: !!conv.archivedAt,
    space: conv.space ? { id: conv.space.id, name: conv.space.name, hasExternal: false } : null,
    audience,
    memberCount,
    ...(peerRow ? { peer: { id: peerRow.userId, name: peerRow.user.name, avatarUrl: org.role === "GUEST" ? null : peerRow.user.avatarUrl, ...(peerVerified ? { verified: true } : {}) } } : {}),
    ...peerSeen,
    me: {
      canPost: mayPost,
      canModerate: canModerateHere,
      muted: !!(facts.mutedUntil && facts.mutedUntil > new Date()),
      oversight: silent && !joined,
      // a topic only (a DM is never his to enter), and not a closed one (it takes no messages)
      canJoin: silent && !joined && facts.kind === "TOPIC" && !conv.closedAt,
      canMakeWork: staff && !hidden,
      canCall: canCall === true,
      canMakeTask: canMakeTask === true,
      canMakeTicket: canMakeTicket === true,
      // «ذكّرني» on a message: the company's switch, and never in silent oversight (a reminder is his own trace; he joins first)
      canRemind: !hidden && reminders,
      canTranslate,
      canMentionAll: facts.kind === "TOPIC" && staff && mayPost,
      canPoll: facts.kind === "TOPIC" && staff && mayPost,
      canChecklist: staff && mayPost && checklistsOn,
      canLocation: mayPost && newScreen && locationSwitch,
      canArticle: staff && mayPost && articlesOn,
      ...recall,
      ...problem,
      orderHints: staff && hintOn,
      // the same rule as `canMark` (must-read-policy.ts), from the one read of the person's box
      canMustRead: staff && mustReadOn && facts.kind === "TOPIC" && (canModerateHere || canAnnounce),
      id: ctx.userId,
    },
    pinnedMessages: pinned.map((m) => ({ id: m.id, authorName: m.author.name, preview: previewOf(m.body, m.deletedAt, { format: chatFormatting }) })),
    chatBubbles,
    chatOutbox,
    chatFormatting,
    chatAlbums,
    silentSend,
    zakiEmojis,
    gifs: newScreen && gifsSwitch,
    replyElsewhere,
    editMedia,
    pollExtras,
    ...(scheduled !== undefined ? { scheduled } : {}),
    linkPreviews: await linkPreviewsOn(ctx.orgId, feature),
    calls,
    whiteboard,
    voiceNotes,
    videoNotes: videoNotesOn && voiceNotes,
    voiceTranscript,
    voiceTelegram,
    voiceLiveText: liveTextOn && voiceNotes,
    imageOcr,
    assistantCall: org.role === "OWNER" /* oversight-ok: the owner's own assistant, not reading */ && isAssistantChatOf(conv.dmKey, ctx.userId) && siteGuide && (await feature("ownerAssistant")),
    digest,
    tgLook: await feature("tgLook"),
    ...(await botFatherFacts(conversationId, conv.dmKey, ctx.userId)),
  };
}

const PAGE_MAX = 50;

/** At most one of `before`, `after`, `around` (a message id); `limit` up to 50. */
export const messagesQuerySchema = z
  .object({
    before: z.string().min(1).max(64).optional(),
    after: z.string().min(1).max(64).optional(),
    around: z.string().min(1).max(64).optional(),
    limit: z.coerce.number().int().min(1).max(PAGE_MAX).optional(),
  })
  .refine((q) => [q.before, q.after, q.around].filter((v) => v !== undefined).length <= 1, { message: "chat.e.page_one_cursor", path: ["before"] });

type PageRow = Awaited<ReturnType<typeof pageRows>>[number];
async function pageRows(where: Prisma.ChatMessageWhereInput, order: "asc" | "desc", take: number) {
  return db.chatMessage.findMany({ where, orderBy: [{ createdAt: order }, { id: order }], take, include: messageInclude() });
}

/**
 * One window of a conversation for one person, oldest first. Without a cursor: the newest `limit`. `before=<id>`: the ones older than it.
 * `after=<id>`: the ones newer than it. `around=<id>`: it, half a window of older ones and half of newer ones. The cursor is the message's
 * `(createdAt, id)`: two messages written in the same instant are ordered by id, so a window boundary can fall between them and neither is
 * skipped nor shown twice (F0.8). Every message leaves through `presentMessage`.
 */
export async function conversationMessages(
  ctx: OrgAccessContext,
  conversationId: string,
  opts: { before?: string; after?: string; around?: string; limit?: number } = {},
): Promise<MessagesPageDto> {
  const scope = chatScope(ctx);
  const { facts, org } = await openConversation(ctx, conversationId, scope);
  const limit = Math.min(Math.max(opts.limit ?? PAGE_MAX, 1), PAGE_MAX);
  const anchorId = opts.before ?? opts.after ?? opts.around;

  const [anchor, people] = await Promise.all([
    anchorId ? db.chatMessage.findFirst({ where: { id: anchorId, conversationId }, select: { id: true, createdAt: true } }) : Promise.resolve(null),
    // a suspended or offboarded person is nobody: not a reader, not a tick (the policy's own rule)
    db.conversationMember.findMany({
      where: { conversationId, user: { memberships: { some: { organizationId: ctx.orgId, status: "ACTIVE" } } } },
      select: { userId: true, lastReadAt: true, lastDeliveredAt: true, user: { select: { name: true, avatarUrl: true } } },
    }),
  ]);
  if (anchorId && !anchor) throw new NotFoundError("chat.e.not_found");

  const olderThan = (a: { id: string; createdAt: Date }, inclusive: boolean): Prisma.ChatMessageWhereInput => ({
    conversationId,
    OR: [{ createdAt: { lt: a.createdAt } }, { createdAt: a.createdAt, id: inclusive ? { lte: a.id } : { lt: a.id } }],
  });
  const newerThan = (a: { id: string; createdAt: Date }): Prisma.ChatMessageWhereInput => ({
    conversationId,
    OR: [{ createdAt: { gt: a.createdAt } }, { createdAt: a.createdAt, id: { gt: a.id } }],
  });

  let rows: PageRow[]; // newest first
  let hasOlder = false;
  let hasNewer = false;
  if (opts.after && anchor) {
    const newer = await pageRows(newerThan(anchor), "asc", limit + 1);
    hasNewer = newer.length > limit;
    hasOlder = true;
    rows = newer.slice(0, limit).reverse();
  } else if (opts.around && anchor) {
    const half = Math.floor(limit / 2);
    const olderLimit = limit - half;
    const [newer, older] = await Promise.all([pageRows(newerThan(anchor), "asc", half + 1), pageRows(olderThan(anchor, true), "desc", olderLimit + 1)]);
    hasNewer = newer.length > half;
    hasOlder = older.length > olderLimit;
    rows = [...newer.slice(0, half).reverse(), ...older.slice(0, olderLimit)];
  } else {
    const older = await pageRows(anchor ? olderThan(anchor, false) : { conversationId }, "desc", limit + 1);
    hasOlder = older.length > limit;
    hasNewer = !!anchor;
    rows = older.slice(0, limit);
  }

  const me = people.find((m) => m.userId === ctx.userId) ?? null;
  const [silentOwners, firstUnread] = await Promise.all([
    silentOwnerIds(ctx.orgId, people.map((m) => m.userId)),
    // a person with no read mark here has nothing «unread» to land on
    me
      ? db.chatMessage.findFirst({
          where: { conversationId, createdAt: { gt: me.lastReadAt }, authorId: { not: ctx.userId }, deletedAt: null, kind: { not: "SYSTEM" } },
          orderBy: [{ createdAt: "asc" }, { id: "asc" }],
          select: { id: true },
        })
      : Promise.resolve(null),
  ]);

  const silent = hasOversight(org);
  const viewer: Viewer = { userId: ctx.userId, role: org.role, oversight: silent, canModerateHere: canModerate(facts, org), isMember: facts.viewerIsMember, canPost: canPost(facts, org, { ownerJoined: facts.viewerIsMember }), ...(rows.some((m) => m.kind === "CHECKLIST") ? { checklists: await scope.feature("chatChecklists") } : {}), linkPreviews: await linkPreviewsOn(ctx.orgId, scope.feature), formatting: await scope.feature("chatFormatting"), ...(await crossViewerOf(ctx.userId, ctx.orgId, org, rows)) };
  // DM ticks: the OTHER person's marks decide my own messages' status; the owner's silent reading never shows as «قرأ»
  let other: { lastDeliveredAt: Date | null; lastReadAt: Date | null } | null = null;
  if (facts.kind === "DM") {
    const o = people.find((m) => m.userId !== ctx.userId) ?? null;
    other = o && silentOwners.has(o.userId) ? { lastDeliveredAt: o.lastDeliveredAt, lastReadAt: null } : o;
  }
  const messages: MessageDto[] = rows.map((row) => presentMessage(row as never, viewer, facts.kind === "DM" && row.authorId === ctx.userId ? dmStatusFor(other, row.createdAt) : undefined));
  // «لازم ينقرأ»: the count and the viewer's own state, for the messages of this window that must be read
  await decorateMustRead(ctx, facts, org, conversationId, rows as never, messages);

  return {
    messages: messages.reverse(), // oldest first in the payload
    hasOlder,
    hasNewer,
    firstUnreadId: firstUnread?.id ?? null,
    readers:
      facts.kind === "DM"
        ? []
        : readersOf(
            rows,
            people.filter((m) => m.userId !== ctx.userId && !silentOwners.has(m.userId)).map((m) => ({ userId: m.userId, name: m.user.name, avatarUrl: m.user.avatarUrl, lastReadAt: m.lastReadAt })),
          ),
  };
}
