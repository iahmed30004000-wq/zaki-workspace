import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { activeOrgCtx } from "@/server/services/integrations";
import { dmMergeOverview } from "@/server/chat/dm-merge-admin";

/** GET: the pairs with two private chats (counts only) and the merges already done. The OWNER rank's alone (403 for anybody else); it writes nothing. */
export async function GET() {
  return withApi(async () => NextResponse.json(await dmMergeOverview(await activeOrgCtx())));
}
