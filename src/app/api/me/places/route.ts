import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { requireActor } from "@/server/policy/actor";
import { placesForApp } from "@/server/services/places-app";

/**
 * GET — the places the person is offered (`{ places: [{ key, href }] }`), for the phone's bar: the site's own map, so a place the person has no
 * right to, or whose feature the company switched off, is not drawn there either. Read-only.
 */
export async function GET() {
  return withApi(async () => {
    const actor = await requireActor();
    return NextResponse.json(await placesForApp(actor));
  });
}
