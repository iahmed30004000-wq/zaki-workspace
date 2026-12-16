/**
 * «ادخل من المتصفح» — the shapes of the hand-over between the desktop program and the site's approval page (pure: the page, the routes and the tests read it).
 *
 * The program makes a one-time `verifier`, keeps it, and sends the browser to the site with `challenge` = base64url(SHA-256(verifier)), a `state` it will recognise
 * on the way back, and the loopback address it listens on (`redirect`, RFC 8252: http://127.0.0.1:<port>/callback). The person, signed in on the site, presses
 * «افتح البرنامج»; the site answers with a one-time code for THAT address; the program shows the code and the verifier to the site and gets its session.
 */

/** The programs that may ask. A new one is a line here, not a new door. */
export const APP_SIGN_IN_CLIENTS = ["windows"] as const;
export type AppSignInClient = (typeof APP_SIGN_IN_CLIENTS)[number];

/** How long a code lives: the time between pressing the button and the program asking for its session. */
export const APP_SIGN_IN_CODE_MS = 5 * 60_000;

/** A SHA-256 challenge as base64url (43 characters, no padding). */
export const CHALLENGE_SHAPE = /^[A-Za-z0-9_-]{43}$/;
/** RFC 7636: 43–128 characters of the unreserved set. */
export const VERIFIER_SHAPE = /^[A-Za-z0-9._~-]{43,128}$/;
/** The program's own random text, echoed back untouched so it can tell its own round trip from somebody else's. */
export const STATE_SHAPE = /^[A-Za-z0-9_-]{16,128}$/;

const LOOPBACK = /^http:\/\/127\.0\.0\.1:([1-9]\d{3,4})\/callback$/;

/** Only the program's own machine: 127.0.0.1, a real port, the one path. Anything else could carry a code to a stranger. */
export function isLoopbackRedirect(uri: unknown): uri is string {
  if (typeof uri !== "string" || uri.length > 64) return false;
  const m = LOOPBACK.exec(uri);
  if (!m) return false;
  const port = Number(m[1]);
  return Number.isInteger(port) && port >= 1024 && port <= 65535;
}

/** The address the browser is sent to with the code (and the program's `state` unchanged). */
export function callbackUrl(redirect: string, code: string, state: string): string {
  return `${redirect}?code=${encodeURIComponent(code)}&state=${encodeURIComponent(state)}`;
}

/** The address the browser is sent to when the person says no. */
export function deniedUrl(redirect: string, state: string): string {
  return `${redirect}?error=access_denied&state=${encodeURIComponent(state)}`;
}

export interface AppSignInAsk {
  challenge: string;
  redirect: string;
  state: string;
  client: AppSignInClient;
}

/** The ask as read from the page's address (or a body): the whole ask or null. */
export function readAppSignInAsk(raw: { challenge?: unknown; redirect?: unknown; state?: unknown; client?: unknown }): AppSignInAsk | null {
  const { challenge, redirect, state, client } = raw;
  if (typeof challenge !== "string" || !CHALLENGE_SHAPE.test(challenge)) return null;
  if (!isLoopbackRedirect(redirect)) return null;
  if (typeof state !== "string" || !STATE_SHAPE.test(state)) return null;
  if (typeof client !== "string" || !(APP_SIGN_IN_CLIENTS as readonly string[]).includes(client)) return null;
  return { challenge, redirect, state, client: client as AppSignInClient };
}
