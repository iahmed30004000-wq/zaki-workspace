import { buildNav } from "@/lib/nav/places";
import type { Actor } from "@/server/policy/actor";
import { orgSummaryOf } from "@/server/services/features";
import { currentSpace } from "@/server/services/current-space";
import { hasActiveReports, navSubjectOf, oneDoorPanelFor } from "@/server/services/nav-order";

/**
 * The places this person is offered — the site's own map (`buildNav`, the one the (app) layout draws the bottom bar and the side menu from),
 * as plain data for the phone: a key and an address each, no words. A place the person may not use, or whose feature the company switched
 * off, is simply not in the list; the phone hides it as the site does. Read-only, computed from the database on every call (never from a
 * cookie), by the same `navSubjectOf` as the layout, so the two can never disagree.
 *
 * ⚠️ Discoverability only: every page and route still refuses for itself.
 */
export async function placesForApp(actor: Actor): Promise<{ places: Array<{ key: string; href: string }> }> {
  const [org, space, supervisor] = await Promise.all([orgSummaryOf(actor.orgId), currentSpace(actor), hasActiveReports(actor)]);
  const subject = navSubjectOf(actor, org?.settings, space, supervisor, await oneDoorPanelFor(actor, org?.settings));
  return { places: buildNav(subject).places.map((p) => ({ key: p.key, href: p.href })) };
}
