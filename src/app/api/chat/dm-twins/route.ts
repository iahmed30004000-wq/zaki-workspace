import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { activeOrgCtx } from "@/server/services/integrations";
import { dmTwinOverview } from "@/server/chat/dm-twins";

/** GET: every pair of people with more than one private chat (the report before any merge). The OWNER's alone (404 for everybody else); it reads and writes nothing. */
export async function GET() {
  return withApi(async () => {
    const ctx = await activeOrgCtx();
    return NextResponse.json(await dmTwinOverview(ctx));
  });
}
