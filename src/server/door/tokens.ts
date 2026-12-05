import { createHash, randomBytes, timingSafeEqual } from "node:crypto";

/**
 * «الباب»: the token another Zaki system sends in `Authorization: Bearer <token>`.
 *
 *   zws_<prefix>.<secret>
 *     prefix  12 hex characters, public: it only FINDS the row (a unique index), it proves nothing
 *     secret  43 base64url characters = 256 random bits
 *
 * The token is shown once, when it is made. Only `prefix` and SHA-256(whole token) are stored; a token has 256 bits of
 * entropy, so a fast hash is the right one (nothing to brute-force), and it is compared in CONSTANT time.
 * Pure (no database): tests/api-door-tokens.test.ts.
 */

export const TOKEN_LABEL = "zws";

/** The permissions of the v1 door (ideas and tasks). A token with none can read nothing and write nothing. Pinned by tests/api-door-tokens.test.ts: v1 never grows. */
export const DOOR_PERMISSIONS = ["ideas.read", "ideas.write", "tasks.read", "tasks.write"] as const;
/** `messages.write` (I1.1b) belongs to `POST /api/v2/messages` only (docs/contracts/workspace-door.v2.md); v1 never asks for it. */
export const DOOR_MESSAGE_PERMISSIONS = ["messages.write"] as const;
/**
 * The scopes of the MCP server (https://workspace.zakiai.io/mcp, docs/contracts/mcp.md): `mcp.tasks` (list, create, move, comment, update, boards) and `mcp.chat` (post, list
 * conversations). Held only by the system «Claude (MCP)» of «توكنات الأنظمة»; /api/v1 never asks for them.
 */
export const DOOR_MCP_PERMISSIONS = ["mcp.tasks", "mcp.chat"] as const;
/**
 * `chat.structure`: arranging the chat of a space (`/api/groups`, `PATCH /api/topics/:id { groupId }`, docs/contracts/chat-groups.md): make, rename, order and fill the groups of topics.
 * Held only by the system «ميوز» of «توكنات الأنظمة»; it reads no message and writes none.
 */
export const DOOR_STRUCTURE_PERMISSIONS = ["chat.structure"] as const;
/**
 * «الميديا باير» (docs/contracts/workspace-door.v1.md, section 12): a person's task there IS its Workspace card, so the system needs more than its own cards.
 *   `tasks.read.all`     the cards of the token's space that are open to the whole space (never a private one, never another space) and who holds them
 *   `tasks.move`         `POST /api/v1/tasks/:id/move`, judged by the app's own move route in the name of the person who moved it
 *   `tasks.comment`      `POST /api/v1/tasks/:id/comments`, the app's own comment route in the name of the person who wrote it
 *   `people.stats.read`  `GET /api/v1/people/stats`: the numbers of «لوحة المالك», counts only
 * SYSTEM-ONLY: they are given by «توكنات الأنظمة» (the owner's page) and refused on «الأتمتة» (src/server/services/api-tokens.ts). v1's own four never grow.
 */
export const DOOR_WORK_PERMISSIONS = ["tasks.read.all", "tasks.move", "people.stats.read", "tasks.comment"] as const;
/**
 * «مركز القيادة» (docs/contracts/command-door.v1.md): the sibling system above all Zaki systems.
 *   `command.read`   `GET /api/v1/command/snapshot`: task counts per role, nothing else (no person, no title, no private card)
 *   `command.write`  `POST /api/v1/command/orders`: ONE order type, `workspace.create_task`, made as the system's own 🤖 account
 * SYSTEM-ONLY (made on «توكنات الأنظمة», the owner's page, and only for an agent account); v1's own four never grow.
 */
export const DOOR_COMMAND_PERMISSIONS = ["command.read", "command.write"] as const;
/** Everything a token can hold: what the management route accepts and what a stored token is read against. */
export const ALL_DOOR_PERMISSIONS = [...DOOR_PERMISSIONS, ...DOOR_MESSAGE_PERMISSIONS, ...DOOR_MCP_PERMISSIONS, ...DOOR_STRUCTURE_PERMISSIONS, ...DOOR_WORK_PERMISSIONS, ...DOOR_COMMAND_PERMISSIONS] as const;
export type DoorPermission = (typeof ALL_DOOR_PERMISSIONS)[number];

export function isDoorPermission(value: unknown): value is DoorPermission {
  return typeof value === "string" && (ALL_DOOR_PERMISSIONS as readonly string[]).includes(value);
}

/** A scope only a system of «توكنات الأنظمة» may hold (the owner's page): never picked by hand on «الأتمتة». */
export function isSystemOnlyPermission(value: string): boolean {
  return (DOOR_WORK_PERMISSIONS as readonly string[]).includes(value) || (DOOR_COMMAND_PERMISSIONS as readonly string[]).includes(value);
}

/** What a token holding `permissions` may do: a write permission also lets it read what it sent in (never anything else). */
export function permits(permissions: readonly string[], needed: DoorPermission): boolean {
  if (permissions.includes(needed)) return true;
  if (needed === "ideas.read") return permissions.includes("ideas.write");
  // reading every open card of the space includes reading the token's own
  if (needed === "tasks.read") return permissions.includes("tasks.write") || permissions.includes("tasks.read.all");
  return false;
}

const TOKEN_SHAPE = /^zws_([0-9a-f]{12})\.([A-Za-z0-9_-]{43})$/;

export interface NewToken {
  /** The whole token: shown once, never stored. */
  token: string;
  prefix: string;
  hash: string;
}

export function hashToken(token: string): string {
  return createHash("sha256").update(token, "utf8").digest("hex");
}

export function generateToken(): NewToken {
  const prefix = randomBytes(6).toString("hex");
  const secret = randomBytes(32).toString("base64url");
  const token = `${TOKEN_LABEL}_${prefix}.${secret}`;
  return { token, prefix, hash: hashToken(token) };
}

/** The prefix of a well-formed token, or null (anything else is refused before a database is asked). */
export function parseToken(token: string): { prefix: string } | null {
  const m = TOKEN_SHAPE.exec(token);
  return m ? { prefix: m[1] as string } : null;
}

/** `Authorization: Bearer <token>` -> the token text; anything else (no header, another scheme, extra words) -> null. */
export function bearerOf(header: string | null): string | null {
  if (!header) return null;
  const m = /^Bearer ([^\s]+)$/i.exec(header.trim());
  return m ? (m[1] as string) : null;
}

/** A hash no token has: compared against when the prefix is unknown, so "no such token" costs the same as "wrong secret". */
const DECOY_HASH = hashToken("zws-decoy-never-issued");

/** Constant-time comparison of the presented token against the stored hash (hex). */
export function tokenMatches(token: string, storedHash: string | null): boolean {
  const presented = Buffer.from(hashToken(token), "hex");
  const stored = Buffer.from(storedHash ?? DECOY_HASH, "hex");
  // both are 32 bytes for any real row; a malformed stored value simply never matches
  if (presented.length !== stored.length) return false;
  const equal = timingSafeEqual(presented, stored);
  return storedHash !== null && equal;
}
