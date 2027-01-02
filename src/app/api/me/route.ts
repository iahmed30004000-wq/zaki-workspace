import { NextResponse } from "next/server";
import { withApi } from "@/server/api";
import { parseJson, profileSchema } from "@/server/validation";
import { requireUser } from "@/server/auth";
import { db } from "@/server/db";
import { updateProfile } from "@/server/services/users";
import { avatarHue } from "@/lib/format";
import { isFeatureOn } from "@/server/services/features";

/**
 * Own profile (never includes passwordHash), plus what the onboarding still asks for. Usable while
 * the onboarding is unfinished: the onboarding page itself relies on it.
 */
export async function GET() {
  return withApi(async () => {
    const user = await requireUser({ allowPending: true });
    const me = await db.user.findUnique({
      where: { id: user.id },
      select: {
        id: true,
        email: true,
        username: true,
        name: true,
        jobTitle: true,
        bio: true,
        locale: true,
        theme: true,
        avatarUrl: true,
        createdAt: true,
      },
    });
    if (!me) {
      return NextResponse.json({ error: "auth.required" }, { status: 401 });
    }
    // the rank of the oldest ACTIVE membership (the one the site's menu draws), read from the database; null for a person with none
    const membership = await db.organizationMember.findFirst({
      where: { userId: user.id, status: "ACTIVE" },
      orderBy: { createdAt: "asc" },
      select: { role: true, organizationId: true },
    });
    // the company's «نغمات الرسائل» switch (`chatSounds`): the phone app plays the chosen tone for a message in every chat only while it is on (the site's layout reads the same switch)
    const chatSounds = membership ? await isFeatureOn(membership.organizationId, "chatSounds") : false;
    return NextResponse.json({
      user: {
        ...me,
        rank: membership?.role ?? null,
        chatSounds,
        hue: avatarHue(me.name),
        mustChangePassword: user.mustChangePassword,
        transparencyPending: user.transparencyPending,
      },
    });
  });
}

export async function PATCH(req: Request) {
  return withApi(async () => {
    const input = await parseJson(profileSchema, req);
    const user = await requireUser({ allowPending: true });
    await updateProfile(user.id, input);
    return NextResponse.json({ ok: true });
  });
}
